# a call with keyword arguments (name: value) is not supported yet
class Finder
  def find(args)
    args.keys.first
  end
end

p Finder.new.find(name: "x")
