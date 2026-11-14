# NoMethodError for a class says "an instance of Class" instead of "class B"
class B
end

begin
  B.new.class.nope
rescue NoMethodError => e
  puts e.message
end
