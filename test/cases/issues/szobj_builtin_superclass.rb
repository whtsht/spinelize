# a class that needs SZObj cannot inherit from a builtin class (StandardError) yet
class AppError < StandardError
  def method_missing(name, *args)
    "app error #{name}"
  end
end

begin
  raise AppError, "boom"
rescue AppError => e
  p e.message
  p e.detail
end
