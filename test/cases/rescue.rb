begin
  raise "boom"
rescue => e
  puts e.message
end

begin
  raise TypeError, "wrong type"
rescue TypeError => e
  puts e.message
ensure
  puts "ensure"
end
