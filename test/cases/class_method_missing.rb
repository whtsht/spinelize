class Repo
  def self.method_missing(name, *args)
    "find by #{name}"
  end

  def hello
    "hello"
  end
end

class SubRepo < Repo
end

p Repo.find_by_name
p SubRepo.find_by_id
p Repo.new.hello
begin
  Repo.new.nope
rescue NoMethodError => e
  p e.message
end
