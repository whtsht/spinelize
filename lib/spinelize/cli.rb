# frozen_string_literal: true

require "optparse"

module Spinelize
  class CLI
    USAGE = <<~TEXT
      Usage: spinelize <command> [options]

      Commands:
        convert ENTRY [-o PATH]  Convert the single file ENTRY and write the result to PATH (default: stdout)
        version                  Print the version
        help                     Print this message
    TEXT

    NOT_IMPLEMENTED = %w[build check].freeze

    def self.start(argv, out: $stdout, err: $stderr) = new(out, err).run(argv)

    def initialize(out, err)
      @out = out
      @err = err
    end

    def run(argv)
      command, *args = argv
      case command
      when "convert" then convert(args)
      when "version" then version
      when "help", "-h", "--help" then help(@out, 0)
      when nil then help(@err, 1)
      when *NOT_IMPLEMENTED then error("#{command}: not implemented yet")
      else error("unknown command '#{command}' (run 'spinelize help' for usage)")
      end
    end

    private

    def convert(args)
      output = nil
      parser = OptionParser.new
      parser.on("-o PATH") { |v| output = v }
      entries = parser.parse(args)
      return error("convert: expected one ENTRY, got #{entries.size}") unless entries.size == 1

      entry = entries[0]
      result = Converter.new(File.read(entry), entry).convert
      output ? File.write(output, result) : @out.print(result)
      0
    rescue OptionParser::ParseError => e
      error("convert: #{e.message}")
    rescue Unsupported, SystemCallError => e
      error(e.message)
    end

    def version
      @out.puts "spinelize #{VERSION}"
      0
    end

    def help(io, status)
      io.print USAGE
      status
    end

    def error(message)
      @err.puts "spinelize: #{message}"
      1
    end
  end
end
