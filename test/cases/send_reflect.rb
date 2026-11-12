class Shape
  def initialize(w, h)
    @w = w
    @h = h
  end

  def area
    @w * @h
  end

  def perimeter
    2 * (@w + @h)
  end
end

class Square < Shape
  def initialize(s)
    super(s, s)
  end
end

s = Shape.new(2, 3)
%w[area perimeter].each do |m|
  p s.send(m)
end
p s.public_send(:area)
p s.__send__("peri" + "meter")

sq = Square.new(4)
p sq.send(:area)
p sq.is_a?(Shape)
p sq.kind_of?(Square)
p s.is_a?(Square)
p sq.instance_of?(Shape)
p sq.nil?
p sq.class == Square
p s.class == Shape
p sq.class.name
p sq.respond_to?(:area)
p sq.respond_to?(:volume)
