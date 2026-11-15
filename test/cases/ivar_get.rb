class Box
  def initialize
    @v = 1
  end
end

p Box.new.instance_variable_get(:@v)
