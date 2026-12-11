# frozen_string_literal: true

require "json"
require "rack"
require "time"

module SubspaceRelay
  # A Rack app that serves a relay; mount it anywhere (Rails:
  # <tt>mount SubspaceRelay::Web.new(relay) => "/news"</tt>).
  #
  # [GET /v1/items]            a page of items (envelope); params +stream+, +kinds+, +sources+ (comma lists), +lang+, +since+ (ISO 8601), +after+ (the +next+ token), +limit+
  # [GET /v1/items/:id]        one item
  # [GET /v1/streams]          the streams with their feed addresses
  # [GET /v1/sources]          the fetch state of the sources
  # [GET /feeds/:stream.atom]  the stream as Atom (param +lang+)
  # [GET /feeds/:stream.json]  the stream as JSON Feed 1.1 (param +lang+)
  # [GET /health]              +ok+ with the number of sources
  class Web
    # How many items a feed output holds.
    FEED_ITEMS = 50

    # Seconds a client may cache an answer.
    MAX_AGE = 60

    # An app serving +relay+ (a SubspaceRelay::Relay).
    def initialize(relay)
      @relay = relay
    end

    # The Rack entry point.
    def call(env)
      request = Rack::Request.new(env)
      return answer(405, { "error" => "method not allowed" }) unless request.get? || request.head?

      route(request)
    rescue Error => e
      answer(400, { "error" => e.message })
    end

    private

    def route(request)
      case request.path_info
      when "/v1/items" then answer(200, Outputs::Envelope.render(page(request)))
      when %r{\A/v1/items/(.+)\z} then item(Rack::Utils.unescape_path(Regexp.last_match(1)))
      when "/v1/streams" then answer(200, { "relay" => WIRE_VERSION, "streams" => streams(request) })
      when "/v1/sources" then answer(200, { "relay" => WIRE_VERSION, "sources" => @relay.status })
      when %r{\A/feeds/([\w-]+)\.(atom|json)\z} then feed(request, Regexp.last_match(1), Regexp.last_match(2))
      when "/health" then answer(200, { "status" => "ok", "sources" => @relay.sources.size })
      else answer(404, { "error" => "not found" })
      end
    end

    def page(request)
      params = request.params
      @relay.page(
        stream: blank(params["stream"]), kinds: list(params["kinds"]), sources: list(params["sources"]),
        lang: blank(params["lang"]), since: blank(params["since"])&.then { |s| Time.iso8601(s) },
        after: blank(params["after"]), limit: (params["limit"] || 50).to_i
      )
    rescue ArgumentError
      raise Error, "bad since: #{params['since']}"
    end

    def item(id)
      found = @relay.item(id)
      found ? answer(200, { "relay" => WIRE_VERSION, "item" => found.to_wire }) : answer(404, { "error" => "not found" })
    end

    def streams(request)
      @relay.streams.map do |stream|
        stream.to_wire.merge("atom" => feed_url(request, stream.name, "atom"),
                             "jsonFeed" => feed_url(request, stream.name, "json"))
      end
    end

    def feed(request, name, format)
      stream = @relay.stream(name) or return answer(404, { "error" => "unknown stream: #{name}" })

      lang = blank(request.params["lang"])
      items = @relay.page(stream: name, lang: lang, limit: FEED_ITEMS).items
      title = "#{@relay.title} — #{stream.title}"
      self_url = feed_url(request, name, format) + (lang ? "?lang=#{Rack::Utils.escape(lang)}" : "")
      if format == "atom"
        body = Outputs::Atom.render(items, title: title, self_url: self_url, link: @relay.link)
        [ 200, headers("application/atom+xml; charset=utf-8"), [ body ] ]
      else
        answer(200, Outputs::JsonFeed.render(items, title: title, self_url: self_url, link: @relay.link),
               "application/feed+json; charset=utf-8")
      end
    end

    def feed_url(request, name, format)
      "#{request.base_url}#{request.script_name}/feeds/#{name}.#{format}"
    end

    def answer(status, body, type = "application/json; charset=utf-8")
      [ status, headers(type), [ JSON.generate(body) ] ]
    end

    def headers(type)
      { "content-type" => type, "cache-control" => "public, max-age=#{MAX_AGE}" }
    end

    def list(value) = blank(value)&.split(",")&.map(&:strip)&.reject(&:empty?)

    def blank(value)
      value = value.to_s.strip
      value.empty? ? nil : value
    end
  end
end
