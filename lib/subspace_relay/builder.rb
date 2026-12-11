# frozen_string_literal: true

module SubspaceRelay
  class Relay
    # The configuration language of SubspaceRelay.configure: every method
    # here is a word of the block.
    class Builder
      # A builder that will make a Relay.
      def initialize
        @settings = {}
        @sources = []
        @streams = []
      end

      # The title of the relay's own feeds.
      def title(value) = @settings[:title] = value.to_s

      # The page the relay's own feeds are about.
      def link(value) = @settings[:link] = value.to_s

      # The store: +:memory+, +:sqlite+ with <tt>path:</tt>, or any object
      # with the methods of SubspaceRelay::Stores::Memory. Raises
      # SubspaceRelay::ConfigurationError for an unknown name.
      def store(kind, **options)
        @settings[:store] =
          case kind
          when :memory then Stores::Memory.new
          when :sqlite then Stores::Sqlite.new(**options)
          when Symbol, String then raise ConfigurationError, "unknown store: #{kind}"
          else kind
          end
      end

      # The HTTP client's limits (see SubspaceRelay::HttpClient.new).
      def http(**options) = @settings[:http] = HttpClient.new(**options)

      # A feed source called +key+ at +url+; +every+ is the interval in
      # seconds, the other options those of SubspaceRelay::Sources::Feed.
      def feed(key, url, every: 1800, **options)
        @sources << Sources::Feed.new(key: key, url: url, interval: every,
                                      **options.transform_values { |v| v.is_a?(Symbol) ? v.to_s : v })
      end

      # Adds any SubspaceRelay::Source.
      def source(source) = @sources << source

      # A stream called +name+ (see SubspaceRelay::Stream.new).
      def stream(name, **options) = @streams << Stream.new(name, **options)

      # The Relay configured so far.
      def build
        Relay.new(**@settings).tap do |relay|
          @sources.each { |s| relay.add_source(s) }
          @streams.each { |s| relay.add_stream(s) }
        end
      end
    end
  end
end
