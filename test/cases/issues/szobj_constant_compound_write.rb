# compound assignment (||=, &&=, +=) to a constant inside a class that needs SZObj is not supported yet
class A
  N ||= 1

  def method_missing(name, *args)
    N
  end
end

p A.new.x
