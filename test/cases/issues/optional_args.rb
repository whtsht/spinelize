# optional parameters are not supported yet
class Greeter
  def greet(name, greeting = "hello")
    "#{greeting}, #{name}"
  end
end

g = Greeter.new
p g.greet("bob")
p g.greet("bob", "hi")
