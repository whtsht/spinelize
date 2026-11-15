# frozen_string_literal: true

require "prism"

module Spinelize
  class Analyzer
    HOOKS = %i[method_missing respond_to_missing?].freeze
    SENDS = %i[send public_send __send__].freeze
    OPERATORS = %i[+ - * / % ** == != < > <= >= <=> << >> & | ^ [] []= ! -@ +@ ~ =~ ===].freeze

    CORE = [BasicObject, Object, Kernel, Module, Class, Comparable, Enumerable, Enumerator, Enumerator::Lazy,
            Enumerator::Yielder, Numeric, Integer, Float, Rational, Complex, String, Symbol, Array, Hash, Range,
            Regexp, MatchData, Proc, Method, UnboundMethod, Binding, NilClass, TrueClass, FalseClass, Struct, Data,
            Set, Time, IO, File, File::Stat, Dir, Random, Encoding, Fiber, Thread, Thread::Mutex, Thread::Queue,
            Thread::ConditionVariable, Math, Process, GC, ObjectSpace, Signal, Marshal, Warning, FileTest,
            Exception, NameError, NoMethodError, KeyError, StopIteration, FrozenError, SystemExit,
            SignalException, SystemCallError, LocalJumpError, UncaughtThrowError, LoadError, SyntaxError,
            NoMatchingPatternKeyError].freeze

    BUILTIN_METHODS = CORE.each_with_object(Set.new) do |mod, set|
      set.merge(mod.instance_methods).merge(mod.private_instance_methods).merge(mod.singleton_methods)
    end.freeze
    CLASS_METHODS = Set.new(Class.instance_methods + Class.private_instance_methods).freeze
    MODULE_METHODS = Set.new(Module.instance_methods + Module.private_instance_methods).freeze

    ClassInfo = Struct.new(:name, :kind, :superclass, :mixins, :instance_names, :singleton_names,
                           :extends_self)

    Scope = Struct.new(:nesting, :owner, :singleton, :in_def, :module_function)

    Result = Struct.new(:classes, :szobj_classes, :dynamic_calls, :receiver_constants, :class_names,
                        :constant_refs, :constant_writes) do
      def szobj?(name) = szobj_classes.include?(name)

      def hidden?(name)
        parts = name.split("::")
        (1...parts.size).any? { |n| szobj?(parts.first(n).join("::")) }
      end

      def constant_ref(node) = constant_refs[node]

      def constant_write(node) = constant_writes[node]

      def dynamic_call?(node) = dynamic_calls.include?(node)

      def receiver_constant(call) = receiver_constants[call]

      def class_name(node) = class_names[node]

      def plain? = szobj_classes.empty? && dynamic_calls.empty?
    end

    def initialize(program)
      @program = program
      @classes = {}
      @assigned = Set.new
      @marked = Set.new
      @mark_all = false
      @defined = Set.new
      @class_names = {}.compare_by_identity
      @pending_supers = []
      @pending_mixins = []
      @pending_receivers = []
      @pending_constants = []
      @constant_writes = {}.compare_by_identity
      @candidates = []
    end

    def analyze
      visit(@program, Scope.new([], nil, false, false, false))
      resolve_pending
      szobj = propagate(@mark_all ? @classes.keys : @marked)
      calls = Set.new.compare_by_identity
      @candidates.each { |call, name| calls << call if dynamic?(call, name) }
      Result.new(@classes, szobj, calls, @receiver_constants, @class_names, @constant_refs, @constant_writes)
    end

    private

    def visit(node, scope)
      case node
      when Prism::ClassNode then visit_namespace(node, :class, scope)
      when Prism::ModuleNode then visit_namespace(node, :module, scope)
      when Prism::SingletonClassNode then visit_singleton_class(node, scope)
      when Prism::DefNode then visit_def(node, scope)
      when Prism::AliasMethodNode then visit_alias(node, scope)
      when Prism::CallNode then visit_call(node, scope)
      when Prism::ConstantWriteNode, Prism::ConstantOrWriteNode, Prism::ConstantAndWriteNode,
           Prism::ConstantOperatorWriteNode, Prism::ConstantTargetNode
        assign(node, [scope.nesting.last, node.name].compact.join("::"))
        visit_children(node, scope)
      when Prism::ConstantPathWriteNode, Prism::ConstantPathOrWriteNode, Prism::ConstantPathAndWriteNode,
           Prism::ConstantPathOperatorWriteNode
        assign(node, definition_name(node.target, scope.nesting))
        visit(node.target.parent, scope) if node.target.parent
        visit(node.value, scope)
      when Prism::ConstantPathTargetNode
        assign(node, definition_name(node, scope.nesting))
        visit(node.parent, scope) if node.parent
      when Prism::ConstantReadNode then @pending_constants << [node, scope.nesting]
      when Prism::ConstantPathNode
        @pending_constants << [node, scope.nesting]
        visit_children(node, scope)
      else visit_children(node, scope)
      end
    end

    def visit_children(node, scope) = node.compact_child_nodes.each { |c| visit(c, scope) }

    def assign(node, name)
      @assigned << name
      @constant_writes[node] = name
    end

    def visit_namespace(node, kind, scope)
      name = definition_name(node.constant_path, scope.nesting)
      info = (@classes[name] ||= ClassInfo.new(name, kind, nil, [], Set.new, Set.new, false))
      @class_names[node] = name
      if kind == :class && node.superclass
        @pending_supers << [info, node.superclass, scope.nesting]
        visit(node.superclass, scope)
      end
      visit(node.body, Scope.new(scope.nesting + [name], name, false, false, false)) if node.body
    end

    def visit_singleton_class(node, scope)
      visit(node.expression, scope)
      known = node.expression.is_a?(Prism::SelfNode) && scope.owner.is_a?(String) && !scope.in_def
      inner = Scope.new(scope.nesting, known ? scope.owner : :unknown, true, false, false)
      visit(node.body, inner) if node.body
    end

    def visit_def(node, scope)
      @defined << node.name
      target, singleton = def_target(node, scope)
      add_method(target, singleton, node.name, scope)
      mark(target) if HOOKS.include?(node.name)
      visit(node.receiver, scope) if node.receiver
      visit(node.parameters, scope) if node.parameters
      inner = Scope.new(scope.nesting, scope.owner, scope.singleton, true, false)
      visit(node.body, inner) if node.body
    end

    def def_target(node, scope)
      recv = node.receiver
      case recv
      when nil then [scope.owner, scope.singleton]
      when Prism::SelfNode
        scope.owner.is_a?(String) && !scope.in_def ? [scope.owner, true] : [:unknown, true]
      when Prism::ConstantReadNode, Prism::ConstantPathNode
        [user_class(recv, scope.nesting) || :unknown, true]
      else [:unknown, true]
      end
    end

    def visit_alias(node, scope)
      name = literal_name(node.new_name)
      if name
        @defined << name
        add_method(scope.owner, scope.singleton, name, scope)
        mark(scope.owner) if HOOKS.include?(name)
      end
      visit_children(node, scope)
    end

    def visit_call(node, scope)
      record_call(node, scope) if node.receiver
      case node.name
      when :define_method then visit_define_method(node, scope)
      when :define_singleton_method then define_names(node)
      when :attr_reader, :attr_writer, :attr_accessor then visit_attr(node, scope)
      when :alias_method then visit_alias_method(node, scope)
      when :include, :prepend, :extend then visit_mixin(node, scope)
      when :module_function then visit_module_function(node, scope)
      when :new, :define then visit_struct(node)
      end
      visit_children(node, scope)
    end

    def visit_define_method(node, scope)
      target, singleton = define_method_target(node, scope)
      name = literal_name(node.arguments&.arguments&.first)
      if name
        @defined << name
        add_method(target, singleton, name, scope)
        mark(target) if HOOKS.include?(name)
      else
        mark(target)
      end
    end

    def define_method_target(node, scope)
      recv = node.receiver
      owner = scope.owner
      case recv
      when nil, Prism::SelfNode then [owner, scope.singleton && !scope.in_def]
      when Prism::ConstantReadNode, Prism::ConstantPathNode then [user_class(recv, scope.nesting) || :unknown, false]
      when Prism::CallNode
        self_class = recv.name == :class && recv.receiver.is_a?(Prism::SelfNode) && owner.is_a?(String)
        self_class ? [owner, false] : [:unknown, false]
      else [:unknown, false]
      end
    end

    def define_names(node)
      name = literal_name(node.arguments&.arguments&.first)
      @defined << name if name
    end

    def visit_attr(node, scope)
      return if node.receiver

      (node.arguments&.arguments || []).each do |arg|
        name = literal_name(arg)
        next unless name

        names = []
        names << name unless node.name == :attr_writer
        names << :"#{name}=" unless node.name == :attr_reader
        names.each do |n|
          @defined << n
          add_method(scope.owner, scope.singleton, n, scope)
        end
      end
    end

    def visit_alias_method(node, scope)
      return if node.receiver

      name = literal_name(node.arguments&.arguments&.first)
      return unless name

      @defined << name
      add_method(scope.owner, scope.singleton, name, scope)
      mark(scope.owner) if HOOKS.include?(name)
    end

    def visit_mixin(node, scope)
      return if node.receiver || scope.in_def || !scope.owner.is_a?(String)

      info = @classes[scope.owner]
      (node.arguments&.arguments || []).each do |arg|
        if arg.is_a?(Prism::SelfNode)
          info.extends_self = true if node.name == :extend
        elsif constant?(arg)
          @pending_mixins << [info, node.name, arg, scope.nesting]
        end
      end
    end

    def visit_module_function(node, scope)
      return if node.receiver || scope.in_def || !scope.owner.is_a?(String)

      args = node.arguments&.arguments || []
      scope.module_function = true if args.empty?
      args.each do |arg|
        name = literal_name(arg)
        @classes[scope.owner].singleton_names << name if name
      end
    end

    def visit_struct(node)
      recv = node.receiver
      return unless recv.is_a?(Prism::ConstantReadNode)
      return unless (recv.name == :Struct && node.name == :new) || (recv.name == :Data && node.name == :define)

      (node.arguments&.arguments || []).each do |arg|
        name = arg.is_a?(Prism::SymbolNode) && literal_name(arg)
        next unless name

        @defined << name
        @defined << :"#{name}=" if recv.name == :Struct
      end
    end

    def record_call(node, scope)
      @pending_receivers << [node, node.receiver, scope.nesting] if constant?(node.receiver)
      return if OPERATORS.include?(node.name) || node.block || node.safe_navigation?

      args = node.arguments&.arguments || []
      return if args.any? { |a| a.is_a?(Prism::KeywordHashNode) || a.is_a?(Prism::ForwardingArgumentsNode) }

      name = SENDS.include?(node.name) ? literal_name(args.first) : node.name
      @candidates << [node, name] if name
    end

    def add_method(target, singleton, name, scope)
      return unless target.is_a?(String)

      info = @classes[target]
      (singleton ? info.singleton_names : info.instance_names) << name
      info.singleton_names << name if !singleton && scope.module_function && !scope.in_def
    end

    def mark(target)
      case target
      when String then @marked << target
      when :unknown then @mark_all = true
      end
    end

    def literal_name(node)
      case node
      when Prism::SymbolNode, Prism::StringNode then node.unescaped.to_sym
      end
    end

    def constant?(node) = node.is_a?(Prism::ConstantReadNode) || node.is_a?(Prism::ConstantPathNode)

    def definition_name(path, nesting)
      case path
      when Prism::ConstantReadNode then [nesting.last, path.name].compact.join("::")
      when Prism::ConstantPathNode, Prism::ConstantPathTargetNode
        return path.name.to_s unless path.parent

        "#{lookup(path.parent, nesting) || path.parent.slice}::#{path.name}"
      end
    end

    def lookup(node, nesting) = candidates(node, nesting).first

    def candidates(node, nesting)
      names =
        case node
        when Prism::ConstantReadNode
          inherited = nesting.empty? ? [] : members(ancestors(nesting.last, Set.new), node.name)
          members(nesting.reverse, node.name) + inherited + [node.name.to_s]
        when Prism::ConstantPathNode
          return [node.name.to_s].select { |name| known_constant?(name) } unless node.parent

          parent = lookup(node.parent, nesting)
          return [] unless parent

          @classes.key?(parent) ? members(ancestors(parent, Set.new), node.name) : ["#{parent}::#{node.name}"]
        else []
        end
      names.uniq.select { |name| known_constant?(name) }
    end

    def members(scopes, name) = scopes.map { |scope| "#{scope}::#{name}" }

    def reference_names(node, nesting)
      names = candidates(node, nesting)
      return names unless names.empty? && node.is_a?(Prism::ConstantPathNode) && node.parent

      parent = lookup(node.parent, nesting)
      @classes.key?(parent) ? ["#{parent}::#{node.name}"] : []
    end

    def ancestors(name, seen)
      return [] unless @classes.key?(name) && seen.add?(name)

      info = @classes[name]
      mixed = ->(kind) { info.mixins.filter_map { |k, mod| mod if k == kind }.reverse }
      sup = info.superclass.is_a?(String) ? ancestors(info.superclass, seen) : []
      mixed.call(:prepend).flat_map { |m| ancestors(m, seen) } + [name] +
        mixed.call(:include).flat_map { |m| ancestors(m, seen) } + sup
    end

    def known_constant?(name) = @classes.key?(name) || @assigned.include?(name)

    def user_class(node, nesting)
      name = lookup(node, nesting)
      name if @classes.key?(name)
    end

    def resolve_pending
      @pending_supers.each do |info, node, nesting|
        info.superclass ||= superclass_of(node, nesting)
      end
      @classes.each_value { |info| info.superclass ||= :unknown if @assigned.include?(info.name) }
      @pending_mixins.each do |info, kind, node, nesting|
        name = user_class(node, nesting)
        info.mixins << [kind, name] if name
      end
      @receiver_constants = {}.compare_by_identity
      @pending_receivers.each do |call, node, nesting|
        name = lookup(node, nesting)
        @receiver_constants[call] = name if name
      end
      @constant_refs = {}.compare_by_identity
      @pending_constants.each do |node, nesting|
        names = reference_names(node, nesting)
        @constant_refs[node] = names unless names.empty?
      end
    end

    def superclass_of(node, nesting)
      return :unknown unless constant?(node)

      user_class(node, nesting) || builtin_class(node.slice)
    end

    def builtin_class(path)
      value = Object.const_get(path)
      value.is_a?(Class) ? value : :unknown
    rescue NameError
      :unknown
    end

    def propagate(seeds)
      edges = Hash.new { |h, k| h[k] = [] }
      @classes.each_value do |info|
        linked = info.mixins.map(&:last)
        linked << info.superclass if info.superclass.is_a?(String)
        linked.each do |other|
          edges[info.name] << other
          edges[other] << info.name
        end
        outer = info.name.rpartition("::").first
        edges[outer] << info.name if @classes.key?(outer)
      end
      result = Set.new(seeds)
      queue = result.to_a
      edges[queue.shift].each { |n| queue << n if result.add?(n) } until queue.empty?
      result
    end

    def dynamic?(call, name)
      return true unless @defined.include?(name) || BUILTIN_METHODS.include?(name)

      owner = @receiver_constants[call]
      return false unless @classes.key?(owner)

      methods = class_level_methods(owner, Set.new)
      !methods.nil? && !methods.include?(name)
    end

    def class_level_methods(name, seen)
      return nil unless seen.add?(name)

      info = @classes[name]
      methods = info.singleton_names.dup
      methods.merge(info.instance_names) if info.extends_self
      info.mixins.each { |kind, mod| methods.merge(@classes[mod].instance_names) if kind == :extend }
      return methods.merge(MODULE_METHODS) if info.kind == :module

      inherited =
        case (sup = info.superclass)
        when nil then Set.new
        when String then class_level_methods(sup, seen)
        when Class then Set.new(sup.singleton_class.instance_methods + sup.singleton_class.private_instance_methods)
        end
      inherited && methods.merge(inherited).merge(CLASS_METHODS)
    end
  end
end
