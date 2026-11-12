# keyword parameters are not supported yet
class Finder
  def find(field:, value:)
    [field, value]
  end
end

f = Finder.new
p f.find(field: :code, value: 1)
p f.find(value: 2, field: :name)
