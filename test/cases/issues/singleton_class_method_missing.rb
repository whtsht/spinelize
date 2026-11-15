# method_missing defined in class << self is not supported yet
class Repo
  class << self
    def method_missing(name, *args)
      "find by #{name}"
    end
  end
end

p Repo.find_by_name
