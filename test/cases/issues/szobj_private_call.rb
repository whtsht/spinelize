# sz_send uses send, so an explicit-receiver call reaches a private method of a plain class
class Plain
  private

  def secret
    1
  end
end

class Dyn
  def method_missing(name, *args)
    "dyn #{name}"
  end
end

p Dyn.new.x
begin
  p Plain.new.secret
rescue NoMethodError => e
  p e.message
end
