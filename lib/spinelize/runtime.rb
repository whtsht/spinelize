class SZObj
  attr_accessor :klass, :name, :sup
  attr_reader :ivars, :mtable

  def initialize(klass)
    @klass = klass
    @ivars = {}
    @name = nil
    @sup = nil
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

def sz_class(name, sup)
  c = SZObj.new(SZ_CLASS)
  c.name = name
  c.sup = sup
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
  return recv.klass if meth == :class
  return sz_is_a?(recv.klass, args[0]) if %i[is_a? kind_of?].include?(meth)
  return recv.klass.equal?(args[0]) if meth == :instance_of?

  mm = recv.klass.lookup(:method_missing)
  return mm.call(recv, [meth] + args) if mm

  raise NoMethodError, "undefined method '#{meth}' for an instance of #{recv.klass.name}"
end

def sz_super(definer, recv, meth, args)
  b = definer.sup&.lookup(meth)
  raise NoMethodError, "super: no superclass method '#{meth}'" unless b

  b.call(recv, args)
end

def sz_new(klass, args)
  o = SZObj.new(klass)
  init = klass.lookup(:initialize)
  if init
    init.call(o, args)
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
SZ_CLASS.define(:name, ->(klass, _args) { klass.name })
