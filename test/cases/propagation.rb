class Base
  def initialize(name)
    @name = name
  end

  def hi
    "hi from #{@name}"
  end
end

class Dyn < Base
  def method_missing(meth, *args)
    "#{@name} caught #{meth}"
  end
end

class Child < Dyn
  def hi
    super + "!"
  end
end

class Sibling < Base
  def extra
    "extra #{@name}"
  end
end

class Plain
  def hello
    "plain hello"
  end
end

class Holder
  def initialize(item)
    @item = item
  end

  def call_it
    @item.anything
  end
end

d = Dyn.new("d")
p d.hi
p d.foo
c = Child.new("c")
p c.hi
p c.bar
s = Sibling.new("s")
p s.hi
p s.extra
p Plain.new.hello
p Holder.new(d).call_it

begin
  Holder.new(Plain.new).call_it
rescue NoMethodError => e
  p e.message
end

begin
  s.nope
rescue NoMethodError => e
  p e.message
end
