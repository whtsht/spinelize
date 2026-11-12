class SZClass
  attr_reader :name, :superclass, :mtable

  def initialize(name, sup)
    @name = name
    @superclass = sup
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

      c = c.superclass
    end
    nil
  end
end

class SZObj
  attr_reader :klass, :ivars

  def initialize(klass)
    @klass = klass
    @ivars = {}
  end
end

def sz_is_a?(klass, target)
  c = klass
  while c
    return true if c.equal?(target)

    c = c.superclass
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
  b = definer.superclass&.lookup(meth)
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
