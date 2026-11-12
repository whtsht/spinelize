# respond_to? returns false for Object's basic methods (they are in no method table)
class Item
end

p Item.new.respond_to?(:nil?)
