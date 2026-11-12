# A::N raises TypeError (a converted class is an SZClass, not a module)
class A
  N = 1
end

p A::N
