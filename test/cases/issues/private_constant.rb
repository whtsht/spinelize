# private_constant is not supported yet
class Item
  SUFFIX = "!"
  private_constant :SUFFIX

  def mark(s)
    s + SUFFIX
  end
end

p Item.new.mark("a")
begin
  Item::SUFFIX
rescue NameError => e
  p e.message
end
