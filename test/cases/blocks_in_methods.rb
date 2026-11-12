class Stats
  def initialize(items)
    @items = items
  end

  def total
    sum = 0
    @items.each { |i| sum += i }
    sum
  end

  def doubled
    @items.map { |i| i * 2 }
  end

  def evens
    @items.select { |i| i.even? }
  end

  def shifted(k)
    @items.map do |i|
      i * k + offset
    end
  end

  def offset
    100
  end
end

s = Stats.new([1, 2, 3, 4])
p s.total
p s.doubled
p s.evens
p s.shifted(10)
