class A
  def method_missing(name, *args)
    name
  end
end

class Sub < A
end

begin
  p A::NOPE
rescue NameError => e
  p e.class
end

begin
  p Sub::NOPE
rescue NameError => e
  p e.class
end
