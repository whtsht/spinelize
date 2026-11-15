# respond_to? does not call respond_to_missing?
class Flexible
  def respond_to_missing?(name, *rest)
    name.to_s.start_with?("get_")
  end
end

f = Flexible.new
p f.respond_to?(:get_x)
p f.respond_to?(:set_x)
