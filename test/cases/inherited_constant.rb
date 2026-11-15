class Parent
  module Dyn
    def self.greet
      "greet"
    end

    def self.method_missing(name, *args)
      "dyn:#{name}"
    end
  end
end

class Child < Parent
  def self.call_greet
    Dyn.greet
  end

  def self.call_missing
    Dyn.anything
  end
end

p Child.call_greet
p Child.call_missing
p Child::Dyn.greet
