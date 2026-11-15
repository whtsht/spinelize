module Outer
  class Dyn
    def method_missing(name, *args)
      "dyn:#{name}"
    end

    class Base
      def base
        "base"
      end
    end

    class Child < Base
      def self.make
        new
      end

      def child
        "#{base}:child"
      end
    end

    module Tool
      def self.tool
        "tool:#{Child.make.child}"
      end
    end
  end
end

class Outer::Dyn::Child
  def reopened
    "reopened"
  end
end

p Outer::Dyn.new.anything
p Outer::Dyn::Child.make.child
p Outer::Dyn::Child.new.reopened
p Outer::Dyn::Tool.tool
p Outer::Dyn::Child.name, Outer::Dyn::Tool.name
p Outer::Dyn::Child.new.is_a?(Outer::Dyn::Base)

begin
  Outer::Dyn::Child.new.missing
rescue NoMethodError => e
  p e.class
end
