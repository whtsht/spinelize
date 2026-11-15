# method_missing defined at the top level (a private Object#method_missing) is not called for builtin values
def method_missing(name, *args)
  "top #{name}"
end

p 1.foo
p "s".bar
p [].baz
