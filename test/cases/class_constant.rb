class A
  N = 1

  def n
    N
  end
end

class B
  N = 2

  def n
    N
  end
end

p A.new.n, B.new.n
