# private is not supported yet
class Finder
  def find(v)
    code(v)
  end

  private

  def code(v)
    v * 2
  end
end

f = Finder.new
p f.find(2)
begin
  f.code(2)
rescue NoMethodError => e
  p e.message
end
