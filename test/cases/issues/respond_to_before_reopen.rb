# respond_to? returns true for a method that a later reopen adds (Spinel builds the method table for the whole program)
class B
end

p B.new.respond_to?(:y)

class B
  def y
    1
  end
end

p B.new.respond_to?(:y)
