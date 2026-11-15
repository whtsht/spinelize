class Item
  private_class_method :new
end

begin
  Item.new
rescue NoMethodError => e
  p e.message
end
