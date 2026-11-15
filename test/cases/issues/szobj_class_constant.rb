# constants in the body of a class that needs SZObj become top-level constants (two such classes share one)
class A
  N = 1

  def method_missing(name, *args)
    N
  end
end

class B
  N = 2

  def method_missing(name, *args)
    N
  end
end

p A.new.x, B.new.x
