# include in a class that needs SZObj is not supported yet
module Greeting
  def greet
    "hi"
  end
end

class Dyn
  include Greeting

  def method_missing(name, *args)
    "dyn #{name}"
  end
end

d = Dyn.new
p d.greet
p d.other
