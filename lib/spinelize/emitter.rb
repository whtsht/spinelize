# frozen_string_literal: true

require "prism"
require_relative "analyzer"

module Spinelize
  class Emitter
    OPERATORS = Analyzer::OPERATORS
    SENDS     = Analyzer::SENDS
    KERNEL    = %i[puts p print pp raise fail warn format sprintf rand sleep loop lambda proc
                   require require_relative Integer Float String Array Hash exit abort gets].freeze
    BUILTIN   = ((Module.instance_methods | Module.private_instance_methods | Class.instance_methods) -
                 %i[new name respond_to? nil? is_a? kind_of? instance_of?]).freeze
    REFUSED   = %i[block_given? instance_variable_get instance_variable_set define_singleton_method
                   extend include prepend alias_method private protected public module_function
                   instance_eval instance_exec class_eval module_eval eval binding method
                   remove_method undef_method const_get const_set].freeze
    CONSTANT_WRITES = [Prism::ConstantWriteNode, Prism::ConstantOrWriteNode, Prism::ConstantAndWriteNode,
                       Prism::ConstantOperatorWriteNode, Prism::ConstantTargetNode, Prism::ConstantPathWriteNode,
                       Prism::ConstantPathOrWriteNode, Prism::ConstantPathAndWriteNode,
                       Prism::ConstantPathOperatorWriteNode, Prism::ConstantPathTargetNode].freeze

    # mode: :native / :class / :method / :dm
    Ctx = Struct.new(:mode, :cls, :meth, :params, :nesting)

    def initialize(source, filename, analysis)
      @src = source.b
      @filename = filename
      @analysis = analysis
      @opened = {}
      @dirty = {}.compare_by_identity
    end

    def emit_program(node) = emit(node, Ctx.new(:native, nil, nil, nil, [])).force_encoding("UTF-8")

    private

    def refuse(node, what)
      raise Unsupported, "#{@filename}:#{node.location.start_line}: unsupported: #{what}"
    end

    def slice(node) = @src.byteslice(node.location.start_offset, node.location.length)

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

    def emit(node, ctx)
      return "nil" if node.nil?
      return emit_native(node, ctx) if ctx.mode == :native

      case node
      when Prism::ClassNode, Prism::ModuleNode then emit_native(node, Ctx.new(:native, nil, nil, nil, ctx.nesting))
      when Prism::ConstantReadNode, Prism::ConstantPathNode then emit_constant(node, ctx)
      when *CONSTANT_WRITES then emit_constant_write(node, ctx)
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
      when Prism::SingletonClassNode then refuse(node, "class << self")
      when Prism::YieldNode then refuse(node, "yield")
      when Prism::AliasMethodNode then refuse(node, "alias")
      when Prism::BlockArgumentNode then refuse(node, "&block")
      when Prism::KeywordHashNode then refuse(node, "keyword arguments")
      else passthrough(node, ctx)
      end
    end

    def emit_native(node, ctx)
      return slice(node) unless dirty?(node)

      case node
      when Prism::ClassNode, Prism::ModuleNode
        name = @analysis.class_name(node)
        return emit_namespace(node, name, ctx) if @analysis.szobj?(name)

        passthrough(node, Ctx.new(:native, nil, nil, nil, ctx.nesting + [name]))
      when Prism::CallNode
        node.receiver && sends?(node, ctx) ? emit_send(node, ctx) : passthrough(node, ctx)
      when Prism::ConstantReadNode, Prism::ConstantPathNode then emit_constant(node, ctx)
      when *CONSTANT_WRITES then emit_constant_write(node, ctx)
      else passthrough(node, ctx)
      end
    end

    def dirty?(node)
      return @dirty[node] if @dirty.key?(node)

      @dirty[node] = rewritten?(node) || node.compact_child_nodes.any? { |c| dirty?(c) }
    end

    def rewritten?(node)
      case node
      when Prism::ClassNode, Prism::ModuleNode then @analysis.szobj?(@analysis.class_name(node))
      when Prism::CallNode then !node.receiver.nil? && sends?(node, Ctx.new(:native))
      when Prism::ConstantReadNode, Prism::ConstantPathNode then hidden_reference?(node)
      when *CONSTANT_WRITES then hidden_write?(node)
      else false
      end
    end

    def hidden_reference?(node) = @analysis.constant_ref(node)&.any? { |name| @analysis.hidden?(name) } || false

    def hidden_write?(node)
      name = @analysis.constant_write(node)
      !name.nil? && @analysis.hidden?(name)
    end

    def const_expr(full, nesting, write: false)
      parts = full.split("::")
      depth = (1...parts.size).find { |n| @analysis.szobj?(parts.first(n).join("::")) }
      return nesting.empty? ? full : "::#{full}" unless depth

      container = parts.first(depth - 1).join("::")
      local = parts.drop(depth - 1).join("__")
      here = write ? container == (nesting.last || "") : container.empty? || nesting.include?(container)
      return local if here

      container.empty? ? "Object::#{local}" : "#{container}::#{local}"
    end

    def emit_constant(node, ctx)
      return passthrough(node, ctx) unless hidden_reference?(node)

      *rest, last = @analysis.constant_ref(node).map { |name| const_expr(name, ctx.nesting) }
      return last if rest.empty?

      "(#{rest.map { |e| "defined?(#{e}) ? #{e} : " }.join}#{last})"
    end

    def emit_constant_write(node, ctx)
      return passthrough(node, ctx) unless hidden_write?(node)

      target = const_expr(@analysis.constant_write(node), ctx.nesting, write: true)
      case node
      when Prism::ConstantWriteNode, Prism::ConstantPathWriteNode then "#{target} = #{emit(node.value, ctx)}"
      when Prism::ConstantTargetNode, Prism::ConstantPathTargetNode then target
      else refuse(node, "compound assignment to a constant inside a class that needs SZObj")
      end
    end

    def sends?(node, ctx)
      return true if @analysis.dynamic_call?(node)
      return false if OPERATORS.include?(node.name) || node.block

      native = ctx.mode == :native
      return false if native && (@analysis.szobj_classes.empty? || node.receiver.is_a?(Prism::SelfNode))

      !plain_constant?(node)
    end

    def plain_constant?(node)
      recv = node.receiver
      return false unless recv.is_a?(Prism::ConstantReadNode) || recv.is_a?(Prism::ConstantPathNode)

      name = @analysis.receiver_constant(node)
      name.nil? || (@analysis.classes.key?(name) && !@analysis.szobj?(name))
    end

    def emit_send(node, ctx)
      refuse(node, "&.") if node.safe_navigation?
      args = node.arguments&.arguments || []
      refuse(node, "keyword arguments") if args.any?(Prism::KeywordHashNode)
      refuse(node, "argument forwarding") if args.any?(Prism::ForwardingArgumentsNode)
      r = emit(node.receiver, ctx)
      return send_call(r, node, ctx) if SENDS.include?(node.name)

      "sz_send(#{r}, #{node.name.inspect}, #{args_array(node, ctx)})"
    end

    def emit_namespace(node, name, ctx)
      ref = @analysis.hidden?(name) ? const_expr(name, ctx.nesting, write: true) : slice(node.constant_path)
      head =
        if node.is_a?(Prism::ClassNode)
          create = "sz_class(#{name.inspect}, #{superclass_name(node, name, ctx)})"
          open_namespace(node, name, ref, :class, create)
        else
          open_namespace(node, name, ref, :module, "sz_module(#{name.inspect})")
        end
      head + (node.body ? emit(node.body, Ctx.new(:class, ref, nil, nil, ctx.nesting)) : "")
    end

    def superclass_name(node, name, ctx)
      return "nil" unless node.superclass

      sup = @analysis.classes[name].superclass
      if sup.is_a?(String) && @analysis.szobj?(sup)
        return @analysis.hidden?(sup) ? const_expr(sup, ctx.nesting) : slice(node.superclass)
      end

      refuse(node, "superclass that is not a user class (#{node.superclass.slice})")
    end

    def open_namespace(node, name, ref, kind, create)
      case @opened[name]
      when nil
        @opened[name] = kind
        "#{ref} = #{create}\n"
      when kind then "# reopen #{name}\n"
      else refuse(node, "#{name} is not a #{kind}")
      end
    end

    def in_body?(ctx) = %i[method dm].include?(ctx.mode)

    def self_ref(node, ctx, what = "self")
      return "__s" if in_body?(ctx)
      return ctx.cls if ctx.mode == :class

      refuse(node, "#{what} at the top level")
    end

    def ivar(node, ctx) = "#{self_ref(node, ctx, "instance variable")}.ivars[#{node.name.inspect}]"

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

      refuse(node, "nested def") unless ctx.mode == :class
      lines, info = prologue(node.parameters, node)
      body = emit(node.body, Ctx.new(:method, ctx.cls, node.name, info, ctx.nesting))
      define(ctx.cls, node.name.inspect, lines, body)
    end

    def emit_singleton_def(node, ctx)
      refuse(node, "def self.x") unless node.receiver.is_a?(Prism::SelfNode) && ctx.mode == :class
      lines, info = prologue(node.parameters, node)
      owner = "#{ctx.cls}.klass"
      body = emit(node.body, Ctx.new(:method, owner, node.name, info, ctx.nesting))
      define(owner, node.name.inspect, lines, body)
    end

    def emit_define_method(node, ctx)
      args = node.arguments&.arguments || []
      blk = node.block
      refuse(node, "define_method needs one name and a block") unless args.size == 1 && blk.is_a?(Prism::BlockNode)
      params = blk.parameters
      refuse(node, "numbered/it parameters") if params && !params.is_a?(Prism::BlockParametersNode)
      lines, info = prologue(params&.parameters, node)
      body = emit(blk.body, Ctx.new(:dm, ctx.cls, nil, info, ctx.nesting))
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
        return passthrough(node, ctx) unless sends?(node, ctx)

        r = emit(node.receiver, ctx)
        return send_call(r, node, ctx) if SENDS.include?(name)

        return "sz_send(#{r}, #{name.inspect}, #{args_array(node, ctx)})"
      end

      if ctx.mode == :class
        return emit_attr(node, ctx) if %i[attr_reader attr_writer attr_accessor].include?(name)
        return emit_define_method(node, ctx) if name == :define_method

        return passthrough(node, ctx) if KERNEL.include?(name)
        return send_call(ctx.cls, node, ctx) if SENDS.include?(name)

        refuse(node, "#{name} in a class body") if BUILTIN.include?(name)
        return "sz_send(#{ctx.cls}, #{name.inspect}, #{args_array(node, ctx)})"
      end

      return passthrough(node, ctx) if KERNEL.include?(name)

      refuse(node, "define_method in a method") if name == :define_method
      refuse(node, "block passed to a user method (#{name})") if node.block
      return send_call("__s", node, ctx) if SENDS.include?(name)

      "sz_send(__s, #{name.inspect}, #{args_array(node, ctx)})"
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
