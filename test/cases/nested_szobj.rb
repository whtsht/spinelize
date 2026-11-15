module Outer
  VERSION = "1.0"

  module Helper
    def self.hi
      "hi"
    end
  end

  class Dyn
    def method_missing(name, *args)
      "#{name}:#{Helper.hi}:#{VERSION}"
    end
  end

  class SubDyn < Dyn
    def extra
      "extra"
    end
  end

  module Tool
    def self.method_missing(name, *args)
      "tool:#{name}"
    end
  end

  def self.make
    Dyn.new
  end
end

class Outer::Dyn
  def compact
    "compact"
  end
end

module Outer
  class Dyn
    def reopened
      "reopened"
    end
  end
end

p Outer::Dyn.new.anything
p Outer::SubDyn.new.other
p Outer::SubDyn.new.extra
p Outer::Dyn.new.compact
p Outer::SubDyn.new.reopened
p Outer.make.from_make
p Outer::Dyn.name
p Outer::SubDyn.name
p Outer::Tool.ping
p Outer::Tool.name
p Outer::SubDyn.new.is_a?(Outer::Dyn)
