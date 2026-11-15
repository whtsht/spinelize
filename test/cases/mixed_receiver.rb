class Greeter
  def initialize(name)
    @name = name
  end

  def name
    @name
  end

  def greet(other)
    "#{@name} greets #{other.name}"
  end
end

class Ghost
  def method_missing(name, *args)
    "ghost:#{name}"
  end
end

g = Greeter.new("alice")
puts g.greet(Greeter.new("bob"))
puts g.greet(Ghost.new)
