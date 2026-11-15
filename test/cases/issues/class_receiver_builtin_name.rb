# Spinel rejects B.new.class.size: size is a core method name, so the Analyzer does not route the call through sz_send
class B
end

begin
  B.new.class.size
rescue NoMethodError => e
  puts e.message
end
