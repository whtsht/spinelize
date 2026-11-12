# yield is not supported yet
class Pair
  def initialize(a, b)
    @a = a
    @b = b
  end

  def each
    yield @a
    yield @b
  end
end

Pair.new(1, 2).each { |x| p x }
