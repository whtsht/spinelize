# frozen_string_literal: true

require_relative "test_helper"

class CLITest < Minitest::Test
  include SpinelizeTest

  parallelize_me!

  def test_version
    r = spinelize("version")
    assert_equal 0, r.exitstatus
    assert_match(/\Aspinelize \d+\.\d+\.\d+\n\z/, r.stdout)
  end

  def test_help
    %w[help -h --help].each do |arg|
      r = spinelize(arg)
      assert_equal 0, r.exitstatus, arg
      assert_match(/\AUsage: spinelize/, r.stdout, arg)
    end
  end

  def test_no_command_prints_usage_and_fails
    r = spinelize
    assert_equal 1, r.exitstatus
    assert_equal "", r.stdout
    assert_match(/\AUsage: spinelize/, r.stderr)
  end

  def test_unknown_command
    r = spinelize("frobnicate")
    assert_equal 1, r.exitstatus
    assert_equal "spinelize: unknown command 'frobnicate' (run 'spinelize help' for usage)\n", r.stderr
  end

  def test_unimplemented_commands
    %w[build check].each do |cmd|
      r = spinelize(cmd)
      assert_equal 1, r.exitstatus, cmd
      assert_equal "spinelize: #{cmd}: not implemented yet\n", r.stderr
    end
  end

  def test_convert_to_stdout
    in_tmpdir do |dir|
      File.write(File.join(dir, "a.rb"), "puts 1 + 2\n")
      r = spinelize("convert", "a.rb", chdir: dir)
      assert_equal 0, r.exitstatus, r.summary
      assert_equal "puts 1 + 2\n", r.stdout
    end
  end

  def test_convert_prepends_the_runtime_when_a_class_needs_it
    in_tmpdir do |dir|
      File.write(File.join(dir, "a.rb"), "class A\n  def method_missing(name) = 1\nend\np A.new.x\n")
      r = spinelize("convert", "a.rb", chdir: dir)
      assert_equal 0, r.exitstatus, r.summary
      assert_includes r.stdout, "class SZObj"
      assert_includes r.stdout, "# ---- converted from a.rb ----\nA = sz_class(\"A\", nil)\n"
    end
  end

  def test_convert_to_file
    in_tmpdir do |dir|
      File.write(File.join(dir, "a.rb"), "puts 1 + 2\n")
      r = spinelize("convert", "a.rb", "-o", "out.rb", chdir: dir)
      assert_equal 0, r.exitstatus, r.summary
      assert_equal "", r.stdout
      assert_equal "3\n", execute(RUBY, "out.rb", chdir: dir).stdout
    end
  end

  def test_convert_needs_exactly_one_entry
    assert_equal "spinelize: convert: expected one ENTRY, got 0\n", spinelize("convert").stderr
    r = spinelize("convert", "a.rb", "b.rb")
    assert_equal 1, r.exitstatus
    assert_equal "spinelize: convert: expected one ENTRY, got 2\n", r.stderr
  end

  def test_convert_unknown_option
    r = spinelize("convert", "--nope", "a.rb")
    assert_equal 1, r.exitstatus
    assert_equal "spinelize: convert: invalid option: --nope\n", r.stderr
  end

  def test_convert_missing_file
    in_tmpdir do |dir|
      r = spinelize("convert", "missing.rb", chdir: dir)
      assert_equal 1, r.exitstatus
      assert_match(/\Aspinelize: No such file or directory .*missing\.rb\n\z/, r.stderr)
    end
  end

  def test_convert_reports_unsupported_construct
    in_tmpdir do |dir|
      File.write(File.join(dir, "a.rb"), "class A\n  def method_missing(name)\n    yield\n  end\nend\n")
      r = spinelize("convert", "a.rb", chdir: dir)
      assert_equal 1, r.exitstatus
      assert_equal "", r.stdout
      assert_equal "spinelize: a.rb:3: unsupported: yield\n", r.stderr
    end
  end

  def test_convert_reports_syntax_error
    in_tmpdir do |dir|
      File.write(File.join(dir, "a.rb"), "def x(\n")
      r = spinelize("convert", "a.rb", chdir: dir)
      assert_equal 1, r.exitstatus
      assert_match(/\Aspinelize: a\.rb:\d+: syntax error: /, r.stderr)
    end
  end

  private

  def in_tmpdir(&)
    Dir.mktmpdir("spinelize-cli-test-", &)
  end
end
