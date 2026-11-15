# a class or module nested in a class that needs SZObj is not supported yet
class Outer
  def method_missing(name, *args)
    name
  end

  class Inner
    def hi
      "hi"
    end
  end
end

p Outer::Inner.new.hi
p Outer.new.anything
