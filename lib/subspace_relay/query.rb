# frozen_string_literal: true

module SubspaceRelay
  # What a reader asks of the store: which items, from where in the order.
  # The order is newest first by +published_at+, ties by +id+ descending.
  #
  # [kinds]   Array of kinds, +nil+ for all
  # [sources] Array of source keys, +nil+ for all
  # [lang]    a language: items in it, and items of unknown language, pass
  # [since]   a Time: only items published after it
  # [before]  a Query::Position: only items after it in the order (paging)
  # [limit]   the most items returned
  Query = Data.define(:kinds, :sources, :lang, :since, :before, :limit) do
    # A query; every filter is optional, +limit+ is capped at MAX_LIMIT.
    def initialize(kinds: nil, sources: nil, lang: nil, since: nil, before: nil, limit: 50)
      super(kinds: kinds&.map(&:to_s), sources: sources&.map(&:to_s), lang: lang&.to_s&.downcase,
            since: since, before: before, limit: limit.to_i.clamp(1, Query::MAX_LIMIT))
    end

    # Whether +item+ passes every filter.
    def admits?(item)
      (kinds.nil? || kinds.include?(item.kind)) &&
        (sources.nil? || sources.include?(item.source)) &&
        (lang.nil? || item.lang.nil? || item.lang == lang || item.lang.start_with?("#{lang}-")) &&
        (since.nil? || item.published_at > since) &&
        (before.nil? || before.after?(item))
    end
  end

  # The most items one query returns.
  Query::MAX_LIMIT = 200

  # A place in the order: the publication time and id of the last item a
  # page held. Its #token is the +next+ cursor of the wire format.
  Query::Position = Data.define(:published_at, :id) do
    # The position just after +item+.
    def self.of(item) = new(published_at: item.published_at, id: item.id)

    # The position a #token stands for. Raises SubspaceRelay::Error when
    # the token is not one.
    def self.from_token(token)
      time, id = token.to_s.tr("-_", "+/").unpack1("m").to_s.force_encoding(Encoding::UTF_8).split("|", 2)
      raise Error, "bad cursor" if id.nil?

      new(published_at: Time.iso8601(time), id: id)
    rescue ArgumentError
      raise Error, "bad cursor"
    end

    # The opaque token of the position.
    def token = [ "#{published_at.utc.iso8601(6)}|#{id}" ].pack("m0").tr("+/", "-_").delete("=")

    # Whether +item+ comes after this position in the order.
    def after?(item)
      item.published_at < published_at || (item.published_at == published_at && item.id < id)
    end
  end

  # One page of a query: its +items+ and the Query::Position to ask from
  # for the next page (+nil+ when this was the last).
  Page = Data.define(:items, :next_position)
end
