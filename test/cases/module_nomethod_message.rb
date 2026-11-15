module Util
end

begin
  Util.nope
rescue NoMethodError => e
  puts e.message
end
