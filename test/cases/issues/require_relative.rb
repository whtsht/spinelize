# require_relative of a user file is not followed (the file is not converted and is looked up from the converted file)
require_relative "require_relative/greeter"

p Greeter.new.hi
