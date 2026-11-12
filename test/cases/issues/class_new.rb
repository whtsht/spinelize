# obj.class.new raises NoMethodError (:new sent to an SZClass is not routed to sz_new)
class Item
  def hi
    "hi"
  end
end

p Item.new.class.new.hi
