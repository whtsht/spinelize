# frozen_string_literal: true

require "minitest/autorun"
require_relative "../lib/spinelize/analyzer"

class AnalyzerTest < Minitest::Test
  parallelize_me!

  DYN = <<~RUBY
    class Dyn
      def method_missing(name, *args) = name
    end
  RUBY

  UTIL = <<~RUBY
    module Util
      def self.twice(x) = x * 2

      def helper = "helper"
    end

    module Other
    end
  RUBY

  def test_method_missing_marks_the_class
    assert_szobj %w[A], <<~RUBY
      class A
        def method_missing(name, *args) = name
      end
    RUBY
  end

  def test_method_missing_in_a_reopen_marks_the_class
    assert_szobj %w[A], <<~RUBY
      class A
        def x = 1
      end

      class A
        def method_missing(name, *args) = name
      end
    RUBY
  end

  def test_class_level_method_missing_marks_the_class
    assert_szobj %w[A], <<~RUBY
      class A
        def self.method_missing(name, *args) = name
      end
    RUBY
  end

  def test_method_missing_in_singleton_class_marks_the_class
    assert_szobj %w[A], <<~RUBY
      class A
        class << self
          def method_missing(name, *args) = name
        end
      end
    RUBY
  end

  def test_respond_to_missing_marks_the_class
    assert_szobj %w[A], <<~RUBY
      class A
        def respond_to_missing?(name, *rest) = true
      end
    RUBY
  end

  def test_define_method_with_a_variable_name_marks_the_class
    assert_szobj %w[A], <<~RUBY
      class A
        %w[x y].each do |key|
          define_method(key) { key }
        end
      end
    RUBY
  end

  def test_define_method_with_an_interpolated_name_marks_the_class
    assert_szobj %w[A], <<~RUBY
      class A
        %w[x y].each do |key|
          define_method("\#{key}?") { true }
        end
      end
    RUBY
  end

  def test_define_method_with_an_expression_name_marks_the_class
    assert_szobj %w[A], <<~RUBY
      class A
        prefix = "with_"
        define_method(prefix + "x") { 1 }
      end
    RUBY
  end

  def test_define_method_on_self_class_in_a_method_marks_the_class
    assert_szobj %w[A], <<~RUBY
      class A
        def add(name)
          self.class.define_method(name) { 1 }
        end
      end
    RUBY
  end

  def test_define_method_on_a_constant_marks_that_class
    assert_szobj %w[A], <<~RUBY
      class A
      end

      class B
      end

      name = :x
      A.define_method(name) { 1 }
    RUBY
  end

  def test_define_method_on_an_unknown_receiver_marks_every_class
    assert_szobj %w[A B M], <<~RUBY
      class A
      end

      class B
      end

      module M
      end

      k = A
      name = :x
      k.define_method(name) { 1 }
    RUBY
  end

  def test_define_method_with_a_literal_name_marks_nothing
    assert_szobj [], <<~RUBY
      class A
        define_method(:x) { 1 }
        define_method("y") { 2 }
      end
    RUBY
  end

  def test_a_class_without_dynamic_features_is_not_marked
    result = analyze(<<~RUBY)
      class A
        attr_reader :x

        def initialize(x)
          @x = x
        end
      end

      p A.new(1).x
    RUBY
    assert_empty result.szobj_classes
    assert_empty result.dynamic_calls
    assert_predicate result, :plain?
  end

  def test_propagates_to_a_subclass
    assert_szobj %w[Child Dyn], <<~RUBY
      #{DYN}
      class Child < Dyn
      end
    RUBY
  end

  def test_propagates_to_a_superclass
    assert_szobj %w[Base Dyn], <<~RUBY
      class Base
      end

      class Dyn < Base
        def method_missing(name, *args) = name
      end
    RUBY
  end

  def test_propagates_to_a_sibling_through_the_superclass
    assert_szobj %w[Base Dyn Sibling], <<~RUBY
      class Base
      end

      class Dyn < Base
        def method_missing(name, *args) = name
      end

      class Sibling < Base
      end
    RUBY
  end

  def test_propagates_through_several_levels
    assert_szobj %w[Child Dyn GrandChild], <<~RUBY
      #{DYN}
      class Child < Dyn
      end

      class GrandChild < Child
      end
    RUBY
  end

  def test_propagation_does_not_depend_on_definition_order
    assert_szobj %w[Child Dyn], <<~RUBY
      class Dyn
      end

      class Child < Dyn
      end

      class Dyn
        def method_missing(name, *args) = name
      end
    RUBY
  end

  def test_does_not_propagate_to_an_unrelated_class
    assert_szobj %w[Dyn], <<~RUBY
      #{DYN}
      class Plain
      end
    RUBY
  end

  def test_does_not_propagate_to_a_class_that_holds_a_reference
    assert_szobj %w[Dyn], <<~RUBY
      #{DYN}
      class Holder
        def initialize(item)
          @item = item
        end

        def call_it = @item.anything
      end

      Holder.new(Dyn.new).call_it
    RUBY
  end

  def test_propagates_to_a_nested_class
    assert_szobj %w[Dyn Dyn::Inner Dyn::Inner::Deep], <<~RUBY
      class Dyn
        def method_missing(name, *args) = name

        class Inner
          module Deep
          end
        end
      end
    RUBY
  end

  def test_propagates_to_a_class_nested_with_a_compact_path
    assert_szobj %w[Dyn Dyn::Inner], <<~RUBY
      #{DYN}
      class Dyn::Inner
      end
    RUBY
  end

  def test_does_not_propagate_from_a_nested_class_to_the_outer_class
    assert_szobj %w[Outer::Dyn], <<~RUBY
      module Outer
        class Dyn
          def method_missing(name, *args) = name
        end
      end
    RUBY
  end

  def test_propagates_from_a_nested_class_to_its_superclass
    assert_szobj %w[Base Dyn Dyn::Inner], <<~RUBY
      class Base
      end

      #{DYN}
      class Dyn
        class Inner < Base
        end
      end
    RUBY
  end

  def test_propagates_from_an_included_module
    assert_szobj %w[C M], <<~RUBY
      module M
        def method_missing(name, *args) = name
      end

      class C
        include M
      end
    RUBY
  end

  def test_propagates_through_an_included_module
    assert_szobj %w[D Dyn M], <<~RUBY
      module M
      end

      class Dyn
        include M

        def method_missing(name, *args) = name
      end

      class D
        include M
      end
    RUBY
  end

  def test_a_class_method_missing_from_the_receiver_class_is_dynamic
    assert_dynamic ["Other.twice(1)"], <<~RUBY
      #{UTIL}
      Other.twice(1)
    RUBY
  end

  def test_an_instance_method_called_on_the_module_is_dynamic
    assert_dynamic ["Util.helper"], <<~RUBY
      #{UTIL}
      Util.helper
    RUBY
  end

  def test_a_method_defined_nowhere_is_dynamic
    assert_dynamic ["B.new.class.nope"], <<~RUBY
      class B
      end

      B.new.class.nope
    RUBY
  end

  def test_send_with_a_literal_name_is_checked_by_that_name
    assert_dynamic ["Other.send(:twice, 1)"], <<~RUBY
      #{UTIL}
      Other.send(:twice, 1)
      Util.send(:twice, 4)
      Util.public_send("twice", 4)
    RUBY
  end

  def test_a_defined_class_method_is_not_dynamic
    assert_dynamic [], <<~RUBY
      #{UTIL}
      Util.twice(3)
    RUBY
  end

  def test_an_inherited_class_method_is_not_dynamic
    assert_dynamic [], <<~RUBY
      class Base
        def self.create = new
      end

      class Child < Base
      end

      Child.create
    RUBY
  end

  def test_builtin_class_and_module_methods_are_not_dynamic
    assert_dynamic [], <<~RUBY
      #{UTIL}
      class Foo
      end

      Foo.new
      Util.name
      Util.respond_to?(:x)
    RUBY
  end

  def test_builtin_and_defined_method_names_are_not_dynamic
    assert_dynamic [], <<~RUBY
      class Point
        def sum = 1
      end

      x = [1, 2]
      x.size
      Point.new.sum
    RUBY
  end

  def test_attr_define_method_and_alias_names_are_not_dynamic
    assert_dynamic [], <<~RUBY
      class A
        attr_reader :r
        attr_writer :w
        define_method(:d) { 1 }
        alias_method :am, :d
        alias al d
      end

      a = A.new
      a.r
      a.w = 1
      a.d
      a.am
      a.al
    RUBY
  end

  def test_a_private_class_method_is_not_dynamic
    assert_dynamic [], <<~RUBY
      class Foo
        def self.secret = 1
        private_class_method :secret
      end

      Foo.secret
    RUBY
  end

  def test_module_function_and_extend_self_define_module_methods
    assert_dynamic [], <<~RUBY
      module F
        module_function

        def f = 1
      end

      module G
        extend self

        def g = 2
      end

      F.f
      G.g
    RUBY
  end

  def test_calls_with_blocks_or_keywords_are_never_dynamic
    assert_dynamic [], <<~RUBY
      #{UTIL}
      Other.twice(1) { 2 }
      Other.twice(k: 1)
      Other&.twice(1)
    RUBY
  end

  def test_records_constant_receivers
    result = analyze(<<~RUBY)
      module M
        class A
        end

        CONFIG = A.new

        A.new
        CONFIG.to_s
      end

      File.read("x")
    RUBY
    calls = result.receiver_constants.to_h { |call, name| [call.slice, name] }
    assert_equal({ "A.new" => "M::A", "CONFIG.to_s" => "M::CONFIG" }, calls)
  end

  def test_resolves_constant_receivers_through_ancestors
    result = analyze(<<~RUBY)
      class Parent
        module Dyn
        end
      end

      module Mixin
        module Tool
        end
      end

      module Dyn
      end

      class Child < Parent
        include Mixin

        Dyn.a
        Tool.b
        Child::Dyn.c
      end

      Child::Tool.d
    RUBY
    calls = result.receiver_constants.to_h { |call, name| [call.slice, name] }
    assert_equal({ "Dyn.a" => "Parent::Dyn", "Tool.b" => "Mixin::Tool", "Child::Dyn.c" => "Parent::Dyn",
                   "Child::Tool.d" => "Mixin::Tool" }, calls)
  end

  def test_lexical_scope_comes_before_ancestors_and_outer_ancestors_are_not_searched
    result = analyze(<<~RUBY)
      class Parent
        module Dyn
        end
      end

      module Dyn
      end

      module Outer
        module Dyn
        end

        class Child < Parent
          Dyn.a
        end
      end

      class Holder < Parent
        class Deep
          Dyn.b
        end
      end
    RUBY
    calls = result.receiver_constants.to_h { |call, name| [call.slice, name] }
    assert_equal({ "Dyn.a" => "Outer::Dyn", "Dyn.b" => "Dyn" }, calls)
  end

  def test_lists_the_candidates_of_a_constant_reference_in_lookup_order
    result = analyze(<<~RUBY)
      Y = 0

      module Outer
        class Base
          def method_missing(name, *args) = name
        end

        class Dyn < Base
          def show = Y
        end
      end

      class Outer::Base
        Y = 1
      end

      module Outer
        Y = 2
      end

      class Outer::Dyn
        Y = 3
      end
    RUBY
    assert_equal [%w[Outer::Dyn::Y Outer::Y Outer::Base::Y Y]], constant_refs(result)["Y"]
  end

  def test_a_scoped_reference_into_a_class_lists_its_ancestors
    result = analyze(<<~RUBY)
      class Base
        N = 1
      end

      class Sub < Base
      end

      Sub::N
      Sub::NOPE
      Missing::N
    RUBY
    assert_equal({ "Base" => [%w[Base]], "Sub" => [%w[Sub], %w[Sub]], "Sub::N" => [%w[Base::N]],
                   "Sub::NOPE" => [%w[Sub::NOPE]] }, constant_refs(result))
  end

  def test_records_the_full_names_of_constant_writes
    result = analyze(<<~RUBY)
      module M
        class A
          N = 1
          X, Y = 2, 3
        end
      end

      M::A::Z = 4
      M::A::W ||= 5
    RUBY
    writes = result.constant_writes.to_h { |node, name| [node.slice[/\A[\w:]+/], name] }
    assert_equal({ "N" => "M::A::N", "X" => "M::A::X", "Y" => "M::A::Y", "M::A::Z" => "M::A::Z",
                   "M::A::W" => "M::A::W" }, writes)
  end

  def test_a_name_inside_a_class_that_needs_szobj_is_hidden
    result = analyze(<<~RUBY)
      module Outer
        class Dyn
          def method_missing(name, *args) = name

          N = 1
        end
      end
    RUBY
    refute result.hidden?("Outer")
    refute result.hidden?("Outer::Dyn")
    assert result.hidden?("Outer::Dyn::N")
    assert result.hidden?("Outer::Dyn::Inner::M")
  end

  private

  def analyze(source)
    result = Prism.parse(source)
    assert_predicate result, :success?, result.errors.map(&:message).join("\n")
    Spinelize::Analyzer.new(result.value).analyze
  end

  def assert_szobj(expected, source)
    assert_equal expected, analyze(source).szobj_classes.to_a.sort
  end

  def assert_dynamic(expected, source)
    assert_equal expected, analyze(source).dynamic_calls.map(&:slice)
  end

  def constant_refs(result)
    result.constant_refs.group_by { |node, _| node.slice }.transform_values { |pairs| pairs.map(&:last) }
  end
end
