# a heredoc whose interpolation contains a converted call is not supported yet
class Dyn
  def method_missing(name, *args)
    "dyn #{name}"
  end
end

d = Dyn.new
puts(<<~TEXT)
  value: #{d.x}
TEXT
