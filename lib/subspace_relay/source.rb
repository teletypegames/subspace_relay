# frozen_string_literal: true

module SubspaceRelay
  # Where items come from. The gem's own source is SubspaceRelay::Sources::Feed;
  # a host with content that has no feed can subclass this one.
  #
  # A source has a #key (unique within a relay, the prefix of its item ids),
  # a #label for people, an #interval in seconds, and #fetch.
  class Source
    # The key, label and fetch interval (seconds) of the source.
    attr_reader :key, :label, :interval

    # A source named +key+, shown as +label+, fetched every +interval+
    # seconds.
    def initialize(key:, label: nil, interval: 1800)
      raise ConfigurationError, "source key is empty" if key.to_s.strip.empty?

      @key = key.to_s
      @label = (label || key).to_s
      @interval = Integer(interval)
    end

    # Fetches what is new since +cursor+ (a Hash the previous fetch
    # returned, empty the first time) with +http+ (a
    # SubspaceRelay::HttpClient). Returns <tt>[items, cursor]</tt>: the
    # items (SubspaceRelay::Item) now in the source and the cursor for the
    # next fetch; +items+ is +nil+ when nothing changed. Raises
    # SubspaceRelay::Error subclasses on failure.
    def fetch(cursor, http:)
      raise NotImplementedError, "#{self.class} does not fetch"
    end
  end
end
