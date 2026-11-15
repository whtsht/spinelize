# frozen_string_literal: true

require "prism"
require_relative "analyzer"
require_relative "emitter"

module Spinelize
  class Unsupported < StandardError; end

  class Converter
    RUNTIME = File.read(File.join(__dir__, "runtime.rb"), encoding: "UTF-8")

    def initialize(source, filename)
      @source = source
      @filename = filename
    end

    def convert
      result = Prism.parse(@source.b.force_encoding("UTF-8"))
      unless result.success?
        e = result.errors.first
        raise Unsupported, "#{@filename}:#{e.location.start_line}: syntax error: #{e.message}"
      end
      analysis = Analyzer.new(result.value).analyze
      return @source if analysis.plain?

      body = Emitter.new(@source, @filename, analysis).emit_program(result.value)
      "#{RUNTIME}\n# ---- converted from #{@filename} ----\n#{body}\n"
    end
  end
end
