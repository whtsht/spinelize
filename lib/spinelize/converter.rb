# frozen_string_literal: true

require "prism"

module Spinelize
  class Unsupported < StandardError; end

  class Converter
    RUNTIME = File.read(File.join(__dir__, "runtime.rb"), encoding: "UTF-8")

    OPERATORS = %i[+ - * / % ** == != < > <= >= <=> << >> & | ^ [] []= ! -@ +@ ~ =~ ===].freeze
    KERNEL    = %i[puts p print pp raise fail warn format sprintf rand sleep loop lambda proc
                   require require_relative Integer Float String Array Hash exit abort gets].freeze
    SENDS     = %i[send public_send __send__].freeze
    BUILTIN   = ((Module.instance_methods | Module.private_instance_methods | Class.instance_methods) -
                 %i[new name respond_to? nil? is_a? kind_of? instance_of?]).freeze
    REFUSED   = %i[block_given? instance_variable_get instance_variable_set define_singleton_method
                   extend include prepend alias_method private protected public module_function
                   instance_eval instance_exec class_eval module_eval eval binding method
                   remove_method undef_method const_get const_set].freeze

    # mode: :top / :class / :method / :dm
    Ctx = Struct.new(:mode, :cls, :meth, :params)

    def initialize(source, filename)
      @src = source.b
      @filename = filename
      @classes = {}
    end

    def convert
      result = Prism.parse(@src.dup.force_encoding("UTF-8"))
      unless result.success?
        e = result.errors.first
        raise Unsupported, "#{@filename}:#{e.location.start_line}: syntax error: #{e.message}"
      end
      body = emit(result.value, Ctx.new(:top)).force_encoding("UTF-8")
      "#{RUNTIME}\n# ---- converted from #{@filename} ----\n#{body}\n"
    end

    private

    def refuse(node, what)
      raise Unsupported, "#{@filename}:#{node.location.start_line}: unsupported: #{what}"
    end

    def passthrough(node, ctx)
      pos = node.location.start_offset
      finish = pos + node.location.length
      out = "".b
      node.compact_child_nodes.sort_by { |c| c.location.start_offset }.each do |child|
        s = child.location.start_offset
        e = s + child.location.length
        refuse(node, "heredoc or similar") if s < pos || e > finish
        out << @src.byteslice(pos, s - pos) << emit(child, ctx)
        pos = e
      end
      out << @src.byteslice(pos, finish - pos)
    end

    def in_body?(ctx) = %i[method dm].include?(ctx.mode)

    def self_ref(node, ctx, what = "self")
      return "__s" if in_body?(ctx)
      return ctx.cls if ctx.mode == :class

      refuse(node, "#{what} at the top level")
    end

    def ivar(node, ctx) = "#{self_ref(node, ctx, "instance variable")}.ivars[#{node.name.inspect}]"

    def emit(node, ctx)
      return "nil" if node.nil?

      case node
      when Prism::ClassNode then emit_class(node, ctx)
      when Prism::DefNode then emit_def(node, ctx)
      when Prism::CallNode then emit_call(node, ctx)
      when Prism::SuperNode, Prism::ForwardingSuperNode then emit_super(node, ctx)
      when Prism::SelfNode then self_ref(node, ctx)
      when Prism::InstanceVariableReadNode then ivar(node, ctx)
      when Prism::InstanceVariableWriteNode
        "(#{ivar(node, ctx)} = #{emit(node.value, ctx)})"
      when Prism::InstanceVariableOperatorWriteNode
        r = ivar(node, ctx)
        "(#{r} = #{r} #{node.binary_operator} (#{emit(node.value, ctx)}))"
      when Prism::InstanceVariableOrWriteNode
        "(#{ivar(node, ctx)} ||= (#{emit(node.value, ctx)}))"
      when Prism::ModuleNode then emit_module(node, ctx)
      when Prism::SingletonClassNode then refuse(node, "class << self")
      when Prism::YieldNode then refuse(node, "yield")
      when Prism::AliasMethodNode then refuse(node, "alias")
      when Prism::BlockArgumentNode then refuse(node, "&block")
      when Prism::KeywordHashNode then refuse(node, "keyword arguments")
      else passthrough(node, ctx)
      end
    end

    def emit_class(node, ctx)
      refuse(node, "nested class") unless ctx.mode == :top
      refuse(node, "namespaced class name") unless node.constant_path.is_a?(Prism::ConstantReadNode)
      name = node.name.to_s
      sup = node.superclass
      sup_name =
        if sup.nil? then "nil"
        elsif sup.is_a?(Prism::ConstantReadNode) && @classes[sup.name.to_s] == :class then sup.name.to_s
        else refuse(node, "superclass that is not a user class (#{sup.slice})")
        end
      head = open_namespace(node, name, :class, "sz_class(#{name.inspect}, #{sup_name})")
      head + (node.body ? emit(node.body, Ctx.new(:class, name)) : "")
    end

    def emit_module(node, ctx)
      refuse(node, "nested module") unless ctx.mode == :top
      refuse(node, "namespaced module name") unless node.constant_path.is_a?(Prism::ConstantReadNode)
      name = node.name.to_s
      head = open_namespace(node, name, :module, "sz_module(#{name.inspect})")
      head + (node.body ? emit(node.body, Ctx.new(:class, name)) : "")
    end

    def open_namespace(node, name, kind, create)
      case @classes[name]
      when nil
        @classes[name] = kind
        "#{name} = #{create}\n"
      when kind then "# reopen #{name}\n"
      else refuse(node, "#{name} is not a #{kind}")
      end
    end

    def prologue(params, node)
      req = []
      rest = nil
      if params
        refuse(node, "optional/post/keyword/block parameters") unless
          params.optionals.empty? && params.posts.empty? && params.keywords.empty? &&
          params.keyword_rest.nil? && params.block.nil?
        params.requireds.each do |r|
          refuse(node, "destructuring parameter") unless r.is_a?(Prism::RequiredParameterNode)
          req << r.name.to_s
        end
        if params.rest
          refuse(node, "anonymous *rest") unless params.rest.name
          rest = params.rest.name.to_s
        end
      end
      lines = ["sz_arity(__a, #{req.size}, #{!rest.nil?})"]
      req.each_with_index { |n, i| lines << "#{n} = __a[#{i}]" }
      lines << "#{rest} = __a[#{req.size}..]" if rest
      [lines, { req: req, rest: rest }]
    end

    def define(cls, name_expr, lines, body)
      "#{cls}.define(#{name_expr}, ->(__s, __a) {\n  #{(lines + [body]).join("\n  ")}\n})"
    end

    def emit_def(node, ctx)
      return emit_singleton_def(node, ctx) if node.receiver
      return passthrough(node, Ctx.new(:top)) if ctx.mode == :top

      refuse(node, "nested def") unless ctx.mode == :class
      lines, info = prologue(node.parameters, node)
      body = emit(node.body, Ctx.new(:method, ctx.cls, node.name, info))
      define(ctx.cls, node.name.inspect, lines, body)
    end

    def emit_singleton_def(node, ctx)
      refuse(node, "def self.x") unless node.receiver.is_a?(Prism::SelfNode) && ctx.mode == :class
      lines, info = prologue(node.parameters, node)
      owner = "#{ctx.cls}.klass"
      body = emit(node.body, Ctx.new(:method, owner, node.name, info))
      define(owner, node.name.inspect, lines, body)
    end

    def emit_define_method(node, ctx)
      args = node.arguments&.arguments || []
      blk = node.block
      refuse(node, "define_method needs one name and a block") unless args.size == 1 && blk.is_a?(Prism::BlockNode)
      params = blk.parameters
      refuse(node, "numbered/it parameters") if params && !params.is_a?(Prism::BlockParametersNode)
      lines, info = prologue(params&.parameters, node)
      body = emit(blk.body, Ctx.new(:dm, ctx.cls, nil, info))
      define(ctx.cls, "(#{emit(args[0], ctx)}).to_sym", lines, body)
    end

    def emit_attr(node, ctx)
      (node.arguments&.arguments || []).map do |a|
        refuse(node, "#{node.name} with a non-symbol") unless a.is_a?(Prism::SymbolNode)
        n = a.unescaped
        defs = []
        unless node.name == :attr_writer
          defs << define(ctx.cls, ":#{n}", ["sz_arity(__a, 0, false)"], "__s.ivars[:@#{n}]")
        end
        unless node.name == :attr_reader
          defs << define(ctx.cls, ":#{n}=", ["sz_arity(__a, 1, false)"], "__s.ivars[:@#{n}] = __a[0]")
        end
        defs.join("\n")
      end.join("\n")
    end

    def args_array(node, ctx) = "[#{(node.arguments&.arguments || []).map { |a| emit(a, ctx) }.join(", ")}]"

    def send_call(recv, node, ctx)
      args = node.arguments&.arguments || []
      refuse(node, "#{node.name} without a name") if args.empty?
      "sz_send(#{recv}, (#{emit(args[0], ctx)}).to_sym, [#{args[1..].map { |a| emit(a, ctx) }.join(", ")}])"
    end

    def emit_call(node, ctx)
      refuse(node, "&.") if node.safe_navigation?
      refuse(node, node.name.to_s) if REFUSED.include?(node.name)
      refuse(node, "&block") if node.block.is_a?(Prism::BlockArgumentNode)
      name = node.name

      if node.receiver
        return passthrough(node, ctx) if OPERATORS.include?(name) || node.block

        recv = node.receiver
        return passthrough(node, ctx) if recv.is_a?(Prism::ConstantReadNode) && !@classes[recv.name.to_s]

        r = emit(recv, ctx)
        return send_call(r, node, ctx) if SENDS.include?(name)

        return "sz_send(#{r}, #{name.inspect}, #{args_array(node, ctx)})"
      end

      case ctx.mode
      when :top
        passthrough(node, ctx)
      when :class
        return emit_attr(node, ctx) if %i[attr_reader attr_writer attr_accessor].include?(name)
        return emit_define_method(node, ctx) if name == :define_method

        return passthrough(node, ctx) if KERNEL.include?(name)
        return send_call(ctx.cls, node, ctx) if SENDS.include?(name)

        refuse(node, "#{name} in a class body") if BUILTIN.include?(name)
        "sz_send(#{ctx.cls}, #{name.inspect}, #{args_array(node, ctx)})"
      else
        return passthrough(node, ctx) if KERNEL.include?(name)

        refuse(node, "define_method in a method") if name == :define_method
        refuse(node, "block passed to a user method (#{name})") if node.block
        return send_call("__s", node, ctx) if SENDS.include?(name)

        "sz_send(__s, #{name.inspect}, #{args_array(node, ctx)})"
      end
    end

    def emit_super(node, ctx)
      refuse(node, "super outside a def in a class") unless ctx.mode == :method
      refuse(node, "super with a block") if node.block
      args =
        if node.is_a?(Prism::ForwardingSuperNode)
          base = "[#{ctx.params[:req].join(", ")}]"
          ctx.params[:rest] ? "#{base} + #{ctx.params[:rest]}" : base
        else
          args_array(node, ctx)
        end
      "sz_super(#{ctx.cls}, __s, #{ctx.meth.inspect}, #{args})"
    end
  end
end
