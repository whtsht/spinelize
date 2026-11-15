class Outer
  class Inner
    def hi
      "hi"
    end
  end
end

p Outer::Inner.new.hi
