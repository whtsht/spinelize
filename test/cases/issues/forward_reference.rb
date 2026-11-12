# X.new for a class defined later in the file is left unconverted (the class is not known yet)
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
