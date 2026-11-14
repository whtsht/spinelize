class Base
  def self.build(label)
    new(label)
  end

  def self.kind
    "base"
  end

  def initialize(label)
    @label = label
  end

  def label
    @label
  end
end

class Derived < Base
  def self.kind
    "derived<" + super + ">"
  end
end

p Base.kind
p Derived.kind
d = Derived.build("x")
p d.label
p d.class.name
p Derived.respond_to?(:build)
p Derived.class.name

class Counter
  @count = 0
  p self.name

  def self.inc
    @count += 1
  end

  def self.count
    @count
  end

  def count
    @count
  end
end

class SubCounter < Counter
end

Counter.inc
Counter.inc
p Counter.count
p SubCounter.count
p Counter.new.count

class Registry
  def self.mark(x)
    @marks ||= []
    @marks << x
  end

  def self.marks
    @marks
  end

  mark :a
  mark :b
end

p Registry.marks

module Store
  def self.wrap(v)
    [v]
  end

  @data = wrap(3)

  def self.data
    @data
  end
end

p Store.data
