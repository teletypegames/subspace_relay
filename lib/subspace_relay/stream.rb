# frozen_string_literal: true

module SubspaceRelay
  # A named view of the stream: the items of some kinds and sources. Every
  # stream has its own JSON, JSON Feed and Atom output.
  class Stream
    # The name, title for people, and the kinds and sources it admits
    # (+nil+: all).
    attr_reader :name, :title, :kinds, :sources

    # A stream called +name+; +kinds+ (from SubspaceRelay::KINDS) and
    # +sources+ (source keys) narrow it, +nil+ admits everything. Raises
    # SubspaceRelay::ConfigurationError on an unknown kind.
    def initialize(name, title: nil, kinds: nil, sources: nil)
      @name = name.to_s
      @title = (title || name.to_s.capitalize).to_s
      @kinds = kinds&.map(&:to_s)
      @sources = sources&.map(&:to_s)
      unknown = Array(@kinds) - KINDS
      raise ConfigurationError, "stream #{name}: unknown kinds #{unknown.join(', ')}" unless unknown.empty?
    end

    # Whether +item+ belongs to the stream.
    def admits?(item)
      (kinds.nil? || kinds.include?(item.kind)) && (sources.nil? || sources.include?(item.source))
    end

    # The stream as the +/v1/streams+ answer lists it.
    def to_wire
      { "name" => name, "title" => title, "kinds" => kinds, "sources" => sources }
    end
  end
end
