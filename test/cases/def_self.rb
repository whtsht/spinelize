class Factory
  def self.build
    new
  end

  def kind
    "factory"
  end
end

p Factory.build.kind
