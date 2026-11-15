class Item
  def head(s)
    s&.slice(0)
  end
end

p Item.new.head("abc"), Item.new.head(nil)
