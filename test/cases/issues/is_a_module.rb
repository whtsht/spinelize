# A.is_a?(Module) and A.is_a?(Class) return false (the constants are CRuby's Module and Class, not SZ_MODULE and SZ_CLASS)
class A
end

p A.is_a?(Module)
p A.is_a?(Class)
