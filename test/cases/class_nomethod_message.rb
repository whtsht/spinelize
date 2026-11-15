class B
end

begin
  B.new.class.nope
rescue NoMethodError => e
  puts e.message
end
