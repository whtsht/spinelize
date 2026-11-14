class SZObj
  attr_accessor :klass, :name, :sup, :singleton
  attr_reader :ivars, :mtable

  def initialize(klass)
    @klass = klass
    @ivars = {}
    @name = nil
    @sup = nil
    @singleton = false
    @mtable = {}
  end

  def define(meth, body)
    @mtable[meth] = body
    meth
  end

  def lookup(meth)
    c = self
    while c
      b = c.mtable[meth]
      return b if b

      c = c.sup
    end
    nil
  end
end

SZ_CLASS = SZObj.new(nil)
SZ_CLASS.klass = SZ_CLASS
SZ_CLASS.name = "Class"
SZ_MODULE = SZObj.new(SZ_CLASS)
SZ_MODULE.name = "Module"
SZ_CLASS.sup = SZ_MODULE

def sz_class(name, sup)
  s = SZObj.new(SZ_CLASS)
  s.singleton = true
  s.sup = sup ? sup.klass : SZ_CLASS
  c = SZObj.new(s)
  c.name = name
  c.sup = sup
  c
end

def sz_module(name)
  s = SZObj.new(SZ_CLASS)
  s.singleton = true
  s.sup = SZ_MODULE
  m = SZObj.new(s)
  m.name = name
  m
end

def sz_class_of(obj)
  c = obj.klass
  c = c.sup while c.singleton
  c
end

def sz_is_a?(klass, target)
  c = klass
  while c
    return true if c.equal?(target)

    c = c.sup
  end
  false
end

def sz_send(recv, meth, args)
  return recv.send(meth, *args) unless recv.is_a?(SZObj)

  b = recv.klass.lookup(meth)
  return b.call(recv, args) if b

  return !recv.klass.lookup(args[0].to_sym).nil? if meth == :respond_to?
  return false if meth == :nil?
  return sz_class_of(recv) if meth == :class
  return sz_is_a?(recv.klass, args[0]) if %i[is_a? kind_of?].include?(meth)
  return sz_class_of(recv).equal?(args[0]) if meth == :instance_of?

  mm = recv.klass.lookup(:method_missing)
  return mm.call(recv, [meth] + args) if mm

  raise NoMethodError, "undefined method '#{meth}' for an instance of #{sz_class_of(recv).name}"
end

def sz_super(definer, recv, meth, args)
  b = definer.sup&.lookup(meth)
  raise NoMethodError, "super: no superclass method '#{meth}'" unless b

  b.call(recv, args)
end

def sz_new(klass, args)
  o = SZObj.new(klass)
  if klass.lookup(:initialize)
    sz_send(o, :initialize, args)
  elsif !args.empty?
    raise ArgumentError, "wrong number of arguments (given #{args.size}, expected 0)"
  end
  o
end

def sz_arity(args, required, rest)
  return if rest ? args.size >= required : args.size == required

  raise ArgumentError, "wrong number of arguments (given #{args.size}, expected #{required}#{"+" if rest})"
end

SZ_CLASS.define(:new, ->(klass, args) { sz_new(klass, args) })
SZ_MODULE.define(:name, ->(mod, _args) { mod.name })
