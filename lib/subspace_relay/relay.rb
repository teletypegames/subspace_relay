# frozen_string_literal: true

module SubspaceRelay
  # A running relay: its sources, its store, its streams and the HTTP
  # client it fetches with. Built with SubspaceRelay.configure.
  #
  #   relay = SubspaceRelay.configure do
  #     title "Example news"
  #     link "https://example.org"
  #     store :sqlite, path: "relay.sqlite3"
  #     feed "blog", "https://example.org/blog.atom", kind: :post, every: 300
  #     stream :all
  #   end
  #   relay.tick
  #   relay.page(stream: :all).items
  class Relay
    # The longest wait between two fetches of a failing source, in seconds.
    MAX_BACKOFF = 6 * 3600

    # The title and page address of the relay's own outputs, its store and
    # its HTTP client.
    attr_reader :title, :link, :store, :http

    # A relay with no sources and no streams yet (see Relay::Builder).
    def initialize(title: "SubspaceRelay", link: nil, store: Stores::Memory.new, http: HttpClient.new)
      @title = title
      @link = link
      @store = store
      @http = http
      @sources = {}
      @streams = {}
    end

    # Adds +source+ (a SubspaceRelay::Source). Raises
    # SubspaceRelay::ConfigurationError when its key is taken.
    def add_source(source)
      raise ConfigurationError, "duplicate source key: #{source.key}" if @sources.key?(source.key)

      @sources[source.key] = source
    end

    # Adds +stream+ (a SubspaceRelay::Stream). Raises
    # SubspaceRelay::ConfigurationError when its name is taken.
    def add_stream(stream)
      raise ConfigurationError, "duplicate stream: #{stream.name}" if @streams.key?(stream.name)

      @streams[stream.name] = stream
    end

    # The sources, in the order they were added.
    def sources = @sources.values

    # The streams, in the order they were added.
    def streams = @streams.values

    # The stream called +name+, or +nil+.
    def stream(name) = @streams[name.to_s]

    # Fetches every source that is due at +now+ (its interval passed since
    # the last fetch; after failures the wait doubles, up to MAX_BACKOFF).
    # A failing source does not stop the others; its old items stay.
    # Returns a Hash of source key => result (see #fetch).
    def tick(now: Time.now)
      sources.select { |source| due?(source, now) }.to_h { |source| [ source.key, fetch(source, now: now) ] }
    end

    # Fetches +source+ now, whether due or not, stores its items and logs
    # the outcome. Returns <tt>{ "created" => n, "updated" => n }</tt>, or
    # <tt>{ "error" => message }</tt> when it failed (the error is logged,
    # not raised).
    def fetch(source, now: Time.now)
      items, cursor = source.fetch(store.cursor(source.key), http: http)
      counts = Array(items).map { |item| store.upsert(item) }.tally
      store.save_cursor(source.key, cursor)
      store.save_log(source.key, success_log(now))
      { "created" => counts.fetch(:created, 0), "updated" => counts.fetch(:updated, 0) }
    rescue Error => e
      store.save_log(source.key, failure_log(source, now, e))
      { "error" => e.message }
    end

    # One page of items: those of +stream+ (a name; +nil+ for all), further
    # narrowed by +kinds+, +sources+ and +lang+, published after +since+,
    # from the +after+ token (the +next+ of the previous page), at most
    # +limit+. Returns a SubspaceRelay::Page. Raises
    # SubspaceRelay::Error for an unknown stream or a bad token.
    def page(stream: nil, kinds: nil, sources: nil, lang: nil, since: nil, after: nil, limit: 50)
      chosen = stream && (self.stream(stream) || raise(Error, "unknown stream: #{stream}"))
      store.page(Query.new(
        kinds: narrow(chosen&.kinds, kinds), sources: narrow(chosen&.sources, sources), lang: lang,
        since: since, before: after && Query::Position.from_token(after), limit: limit
      ))
    end

    # The item with +id+, or +nil+.
    def item(id) = store.find(id)

    # The fetch state of every source: <tt>{ "key", "label", "url",
    # "interval", "items", "lastSuccessAt", "lastErrorAt", "lastError",
    # "failures" }</tt>.
    def status
      sources.map do |source|
        log = store.log(source.key)
        { "key" => source.key, "label" => source.label, "url" => source.respond_to?(:url) ? source.url : nil,
          "interval" => source.interval, "items" => store.count(source.key),
          "lastSuccessAt" => log["lastSuccessAt"], "lastErrorAt" => log["lastErrorAt"],
          "lastError" => log["lastError"], "failures" => log.fetch("failures", 0) }
      end
    end

    # Runs #tick every +every+ seconds until +stop+ (a callable) answers
    # true; for a relay in its own process (see +bin/subspace-relay+).
    def run(every: 60, stop: -> { false })
      until stop.call
        tick
        sleep every
      end
    end

    private

    def due?(source, now)
      log = store.log(source.key)
      last = log["lastErrorAt"] && log.fetch("failures", 0).positive? ? log["lastErrorAt"] : log["lastSuccessAt"]
      return true if last.nil?

      wait = source.interval * (2**[ log.fetch("failures", 0), 10 ].min)
      now - Time.iso8601(last) >= [ wait, [ MAX_BACKOFF, source.interval ].max ].min
    end

    def narrow(configured, asked)
      return configured&.dup if asked.nil?
      return asked.map(&:to_s) if configured.nil?

      configured & asked.map(&:to_s)
    end

    def success_log(now)
      { "lastSuccessAt" => now.utc.iso8601, "failures" => 0 }
    end

    def failure_log(source, now, error)
      old = store.log(source.key)
      old.merge("lastErrorAt" => now.utc.iso8601, "lastError" => error.message[0, 300],
                "failures" => old.fetch("failures", 0) + 1)
    end
  end
end
