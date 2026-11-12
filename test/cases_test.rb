# frozen_string_literal: true

require_relative "test_helper"

class CasesTest < Minitest::Test
  include SpinelizeTest

  parallelize_me!

  REPRODUCED = Thread::Queue.new

  Minitest.after_run do
    list = Array.new(REPRODUCED.size) { REPRODUCED.pop }.sort
    unless list.empty?
      puts "\nKnown issues reproduced: #{list.size}"
      list.each { |l| puts "  #{l}" }
    end
  end

  Dir[File.join(__dir__, "cases", "*.rb")].each do |path|
    name = File.basename(path, ".rb")
    define_method("test_#{name}") { check_case(name, path) }
  end

  Dir[File.join(__dir__, "cases", "issues", "*.rb")].each do |path|
    name = File.basename(path, ".rb")
    define_method("test_issue_#{name}") { check_issue(name, path) }
  end

  private

  def check_case(name, path)
    problem = run_stages(name, path)
    skip "spinel not found; skipped the Spinel stage (the CRuby stage matched)" if problem == :no_spinel
    flunk problem if problem
    pass
  end

  def check_issue(name, path)
    problem = run_stages(name, path)
    flunk "the issue no longer reproduces; move the file to test/cases/ (#{description(path)})" if problem.nil?
    skip "spinel not found; cannot decide whether the issue reproduces" if problem == :no_spinel
    REPRODUCED << "#{name}: #{description(path)}"
    pass
  end

  def run_stages(name, path)
    Dir.mktmpdir("spinelize-test-") do |dir|
      expected = execute(RUBY, path, chdir: dir)
      assert expected.success?,
             "the original code does not exit successfully on CRuby (broken case)\n#{expected.summary}"

      conv = convert(path, chdir: dir)
      return "conversion failed\n#{conv.summary}" unless conv.success?

      converted = File.join(dir, "#{name}.rb")
      File.write(converted, conv.stdout)

      ruby = execute(RUBY, converted, chdir: dir)
      return mismatch("running the converted code on CRuby", expected, ruby) unless ruby.same_as?(expected)

      return :no_spinel unless SPINEL

      bin = File.join(dir, name)
      comp = execute(SPINEL, converted, "-o", bin, chdir: dir)
      return "Spinel failed to compile the converted code\n#{comp.summary}" unless comp.success?

      native = execute(bin, chdir: dir)
      unless native.same_as?(expected)
        return mismatch("running the converted code compiled by Spinel", expected, native)
      end

      nil
    end
  end

  def mismatch(stage, expected, actual)
    "#{stage} gave a different result from running the original code on CRuby\n" \
      "=== expected\n#{expected.summary}=== actual\n#{actual.summary}"
  end
end
