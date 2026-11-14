module Util
  def self.twice(x)
    x * 2
  end

  def self.quad(x)
    twice(twice(x))
  end

  def self.remember(v)
    @last = v
  end

  def self.last
    @last
  end

  def helper
    "helper"
  end
end

module Util
  def self.label
    "util:" + name
  end
end

module Other
end

p Util.twice(3)
p Util.quad(5)
Util.remember("x")
p Util.last
p Util.label
p Util.name
p Util.class.name
p Util.respond_to?(:twice)
p Util.respond_to?(:nope)
p Util.send(:twice, 4)
p Util.public_send("quad", 1)

begin
  Other.twice(1)
rescue NoMethodError
  p :other_has_no_twice
end

begin
  Util.helper
rescue NoMethodError
  p :helper_is_not_a_module_method
end

p Other.respond_to?(:twice)
p Util.respond_to?(:helper)
