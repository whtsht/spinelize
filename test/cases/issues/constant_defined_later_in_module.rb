# Spinel resolves Y in a module to the Outer::Y that the module defines later, so a call made before that definition raises NameError instead of returning the top-level Y
Y = "top"

module Outer
  def self.show
    Y
  end
end

p Outer.show

module Outer
  Y = "Outer::Y"
end

p Outer.show
