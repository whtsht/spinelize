# frozen_string_literal: true

require "minitest/autorun"
require "open3"
require "tmpdir"
require "rbconfig"

module SpinelizeTest
  ROOT = File.expand_path("..", __dir__)
  LIB = File.join(ROOT, "lib")
  EXE = File.join(ROOT, "exe", "spinelize")
  RUBY = RbConfig.ruby
  SPINEL = ENV["SPINELIZE_SPINEL"] ||
           ENV.fetch("PATH", "").split(File::PATH_SEPARATOR)
              .map { |d| File.join(d, "spinel") }
              .find { |f| File.file?(f) && File.executable?(f) }

  Run = Struct.new(:stdout, :stderr, :exitstatus, :termsig) do
    def success? = termsig.nil? && exitstatus.zero?

    def same_as?(other) = stdout == other.stdout && exitstatus == other.exitstatus && termsig == other.termsig

    def status_label = termsig ? "signal #{termsig}" : exitstatus.to_s

    def summary
      "status: #{status_label}\n--- stdout\n#{stdout}--- stderr\n#{SpinelizeTest.tail(stderr)}"
    end
  end

  module_function

  def execute(*cmd, chdir: ROOT)
    out, err, st = Open3.capture3(*cmd, chdir: chdir)
    Run.new(out, err, st.exitstatus, st.termsig)
  end

  def spinelize(*, chdir: ROOT) = execute(RUBY, "-I", LIB, EXE, *, chdir: chdir)

  def convert(src, chdir: ROOT) = spinelize("convert", src, chdir: chdir)

  def description(path) = File.foreach(path).first.to_s[/\A#\s*(.*?)\s*\z/, 1]

  def tail(text, limit = 40)
    lines = text.lines
    lines.size > limit ? "(#{lines.size - limit} leading lines omitted)\n" + lines.last(limit).join : text
  end
end
