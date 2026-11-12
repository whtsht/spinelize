class Greeter
  def hello(name)
    "hello, #{name}"
  end
end

class Proxy
  def initialize(target)
    @target = target
    @calls = 0
  end

  def method_missing(name, *args)
    @calls += 1
    @target.send(name, *args)
  end

  def calls
    @calls
  end
end

px = Proxy.new(Greeter.new)
p px.hello("bob")
p px.calls

class Proxy
  def hello(name)
    "proxy hello, #{name}"
  end
end

p px.hello("bob")
p px.calls

class Ghost
  def method_missing(name, *args)
    "ghost #{name} #{args.size}"
  end
end

g = Ghost.new
p g.anything
p g.other(1, 2)

begin
  Greeter.new.missing
rescue NoMethodError => e
  p e.message
end
