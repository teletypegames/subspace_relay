require_relative "lib/subspace_relay/version"

Gem::Specification.new do |spec|
  spec.name        = "subspace_relay"
  spec.version     = SubspaceRelay::VERSION
  spec.authors     = [ "Teletype Games" ]
  spec.summary     = "Weaves RSS and Atom feeds into one chronological content stream"
  spec.description = "Reads RSS 2.0, RDF and Atom feeds with namespace extensions, keeps their entries as " \
                     "items of one shape, and serves named streams of them as JSON, JSON Feed and Atom, " \
                     "from Ruby or from a mountable Rack app."
  spec.license     = "MIT"
  spec.homepage    = "https://teletypegames.org"

  spec.required_ruby_version = ">= 3.2"

  spec.metadata["allowed_push_host"] = "https://git.teletypegames.org/api/packages/engines/rubygems"
  spec.metadata["source_code_uri"]   = "https://git.teletypegames.org/engines/subspace-relay"
  spec.metadata["documentation_uri"] = "https://wiki.teletypegames.org/rdoc/subspace_relay/latest/"

  spec.files       = Dir["lib/**/*", "bin/*", "README.md", "LICENSE"]
  spec.bindir      = "bin"
  spec.executables = [ "subspace-relay" ]

  spec.add_dependency "rack", ">= 2.2"
  spec.add_dependency "rexml", "~> 3.2"
end
