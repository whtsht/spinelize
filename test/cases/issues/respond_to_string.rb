# respond_to? with a String name returns false (the name is not converted with to_sym)
class Item
  attr_reader :name
end

p Item.new.respond_to?("name")
