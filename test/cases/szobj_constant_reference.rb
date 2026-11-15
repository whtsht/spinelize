class A
  N = 1
  X, Y = 2, 3
  LIST = [N, X, Y]

  def method_missing(name, *args)
    "#{name}:#{N}"
  end

  class Inner
    M = "inner"

    def self.m
      M
    end
  end
end

module Outer
  class Dyn
    LABEL = "dyn"

    def method_missing(name, *args)
      "#{LABEL}:#{name}"
    end
  end
end

class Outer::Dyn
  EXTRA = "extra"

  def extra
    "#{EXTRA}:#{LABEL}"
  end
end

class Sub < A
  def sub
    N + X
  end
end

A::LATE = 4

p A::N, A::LIST, A::Inner::M, A::Inner.m, A::LATE
p A.new.hello
p Outer::Dyn::LABEL, Outer::Dyn::EXTRA
p Outer::Dyn.new.anything, Outer::Dyn.new.extra
p Sub::N, Sub.new.sub, Sub.new.other
