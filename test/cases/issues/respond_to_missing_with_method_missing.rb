# respond_to? does not call respond_to_missing? on a class that also defines method_missing
class Dyn
  def method_missing(name, *args)
    "got #{name}"
  end

  def respond_to_missing?(name, *rest)
    name.to_s.start_with?("get_")
  end
end

d = Dyn.new
p d.get_x
p d.respond_to?(:get_x)
p d.respond_to?(:set_x)
