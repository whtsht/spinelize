# include of a user module is not supported yet
module Greeting
  def greet
    "hello, " + name
  end
end

class Person
  include Greeting
  attr_reader :name

  def initialize(name)
    @name = name
  end
end

p Person.new("bob").greet
