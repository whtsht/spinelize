class A
end

class B < A
end

p B.new.class.superclass == A
