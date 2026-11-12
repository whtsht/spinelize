class Item
  attr_reader :name
end

p Item.new.respond_to?("name")
