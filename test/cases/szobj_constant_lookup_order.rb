Y = "top"

module Outer
  class Base
    def method_missing(name, *args)
      name
    end
  end

  class Dyn < Base
    def show
      Y
    end
  end
end

p Outer::Dyn.new.show

class Outer::Base
  Y = "Base::Y"
end

p Outer::Dyn.new.show

module Outer
  Y = "Outer::Y"
end

p Outer::Dyn.new.show

class Outer::Dyn
  Y = "Dyn::Y"
end

p Outer::Dyn.new.show
p Y
