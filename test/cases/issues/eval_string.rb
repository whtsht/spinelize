# eval of a string is not supported yet
class Calc
  def double(x)
    x * 2
  end
end

code = "Calc.new.double(" + "21)"
p eval(code)
