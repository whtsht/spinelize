# obj.class.superclass raises NoMethodError (superclass is not in the method table of Class)
class A
end

class B < A
end

p B.new.class.superclass == A
