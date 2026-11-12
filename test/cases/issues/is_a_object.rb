# is_a?(Object) returns false (Object is not at the end of the ancestor chain)
class Item
end

p Item.new.is_a?(Object)
