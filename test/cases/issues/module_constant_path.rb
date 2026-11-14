# M::N raises TypeError (a converted module is an SZObj, not a Ruby module)
module M
  N = 1
end

p M::N
