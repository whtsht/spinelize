class Point
  attr_reader :x
  attr_writer :y
  attr_accessor :label

  def initialize(x, y)
    @x = x
    @y = y
    @label = "p"
  end

  def y_value
    @y
  end

  def sum
    @x + @y
  end

  def scale(k)
    @x = @x * k
    @y *= k
    self
  end

  def describe(*tags)
    "#{label}(#{x}, #{y_value}) [#{tags.join(",")}]"
  end
end

pt = Point.new(1, 2)
p pt.x
p pt.y_value
pt.y = 5
p pt.sum
pt.label = "q"
p pt.label
p pt.scale(3).sum
puts pt.describe
puts pt.describe("a", "b")

class Counter
  def count
    @n ||= 0
    @n += 1
  end
end

c = Counter.new
c.count
p c.count

begin
  Point.new(1)
rescue ArgumentError => e
  p e.message
end

begin
  pt.sum(1)
rescue ArgumentError => e
  p e.message
end

begin
  Counter.new(1)
rescue ArgumentError => e
  p e.message
end
