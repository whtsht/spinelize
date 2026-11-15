# a call with keyword arguments on a receiver that may be an SZObj is not supported yet
class Plain
  def pick(key:)
    key
  end
end

class Dyn
  def method_missing(name, *args)
    "dyn #{name}"
  end
end

p Plain.new.pick(key: 1)
p Dyn.new.x
