# frozen_string_literal: true

require_relative "lib/spinelize/version"

Gem::Specification.new do |spec|
  spec.name = "spinelize"
  spec.version = Spinelize::VERSION
  spec.authors = ["whtsht"]

  spec.summary = "Rewrites Ruby programs into the subset of Ruby that Spinel can compile"
  spec.description = "An unofficial converter that statically rewrites a Ruby project and its gem " \
                     "dependencies so that Spinel (https://github.com/matz/spinel) can compile them " \
                     "into a single executable."
  spec.homepage = "https://github.com/whtsht/spinelize"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.4"
  spec.metadata["rubygems_mfa_required"] = "true"

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) || f.start_with?(*%w[bin/ Gemfile .gitignore .rubocop.yml test/])
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_dependency "prism"
end
