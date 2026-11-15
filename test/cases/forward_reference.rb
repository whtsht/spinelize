class Factory
  def build
    Widget.new
  end
end

class Widget
  def name
    "widget"
  end
end

p Factory.new.build.name
