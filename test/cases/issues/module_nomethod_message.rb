# NoMethodError for a module says "an instance of Module" instead of "module Util"
module Util
end

begin
  Util.nope
rescue NoMethodError => e
  puts e.message
end
