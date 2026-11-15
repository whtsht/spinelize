module Outer
  module Inner
    def self.hi
      "hi"
    end
  end
end

p Outer::Inner.hi
