class Animal
  def initialize(name)
    @name = name
  end

  def name
    @name
  end

  def speak
    "..."
  end

  def describe(prefix)
    "#{prefix}: #{name} says #{speak}"
  end
end

class Dog < Animal
  def initialize(name, breed)
    super(name)
    @breed = breed
  end

  def speak
    "Woof"
  end

  def describe(prefix)
    super + " (#{@breed})"
  end
end

class Puppy < Dog
  def speak
    super() + "!"
  end

  def describe(prefix)
    "[" + super("puppy") + "]"
  end
end

a = Animal.new("generic")
d = Dog.new("Rex", "lab")
pup = Puppy.new("Bit", "pug")
puts a.describe("A")
puts d.describe("D")
puts pup.describe("P")

class Animal
  def speak
    "(silence)"
  end

  def legs
    4
  end
end

puts a.describe("A2")
p pup.legs
p d.is_a?(Animal)
p pup.is_a?(Dog)
p a.is_a?(Dog)
p pup.instance_of?(Dog)
p pup.instance_of?(Puppy)
