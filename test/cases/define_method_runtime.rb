class Settings
  def initialize
    @values = {}
  end

  def set(key, value)
    @values[key] = value
  end

  %w[host port user].each do |key|
    define_method(key) do
      @values[key]
    end

    define_method("#{key}_set?") do
      !@values[key].nil?
    end
  end

  prefix = "with_"
  define_method(prefix + "default") do |key, default|
    v = @values[key]
    v.nil? ? default : v
  end
end

s = Settings.new
s.set("host", "example.com")
p s.host
p s.host_set?
p s.user_set?
p s.with_default("user", "guest")
p s.with_default("host", "none")
s.set("port", "8080")
name = "po" + "rt"
p s.send(name)
p s.respond_to?(:user)
p s.respond_to?(:password)
