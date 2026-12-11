# frozen_string_literal: true

require "time"

module SubspaceRelay
  # The kinds an item can have. An unknown kind from a feed or a source
  # falls back to +article+.
  KINDS = %w[release software post artwork track video article].freeze

  # The longest summary an item keeps, in characters.
  SUMMARY_LIMIT = 500

  # One entry of the stream, whatever source it came from.
  #
  # [id]           stable and unique across sources: <tt><source>:<native id></tt>
  # [kind]         one of KINDS
  # [source]       the key of the source it came from
  # [source_label] the name of that source for people
  # [title]        one line of plain text
  # [summary]      plain text, at most SUMMARY_LIMIT characters, may be empty
  # [url]          where the content lives
  # [published_at] when it appeared (a Time); the stream is ordered by it
  # [updated_at]   when it last changed (a Time)
  # [authors]      names, an Array of String
  # [lang]         a language tag (+en+, +hu+) or +nil+ when unknown
  # [tags]         an Array of String
  # [media]        an Array of Hash: <tt>{ "type" => "image", "url" => …, "width" => …, "height" => … }</tt>;
  #                 an audio or video enclosure is <tt>{ "type" => "audio", "url" => …, "mimeType" => …, "length" => … }</tt>
  # [license]      a licence name or URL, or +nil+
  # [extra]        a Hash of kind-specific fields with String keys
  Item = Data.define(
    :id, :kind, :source, :source_label, :title, :summary, :url,
    :published_at, :updated_at, :authors, :lang, :tags, :media, :license, :extra
  ) do
    # Builds an item; every field but +id+, +source+, +title+, +url+ and
    # +published_at+ is optional. Text fields are cleaned, the summary is
    # cut to SUMMARY_LIMIT, an unknown +kind+ becomes +article+ and a missing
    # +updated_at+ is +published_at+. Raises SubspaceRelay::InvalidItem when
    # a required field is empty or a time is unreadable.
    def initialize(id:, source:, title:, url:, published_at:, kind: "article", source_label: nil, summary: "",
                   updated_at: nil, authors: [], lang: nil, tags: [], media: [], license: nil, extra: {})
      raise InvalidItem, "item id is empty" if id.to_s.strip.empty?
      raise InvalidItem, "item #{id} has no url" if url.to_s.strip.empty?
      raise InvalidItem, "item #{id} has no publication time" if published_at.nil?

      published = Item.time(published_at)
      super(
        id: id.to_s, kind: KINDS.include?(kind.to_s) ? kind.to_s : "article",
        source: source.to_s, source_label: (source_label || source).to_s,
        title: Item.line(title).then { |t| t.empty? ? "(untitled)" : t },
        summary: Text.truncate(Item.line(summary), SUMMARY_LIMIT), url: url.to_s.strip,
        published_at: published, updated_at: updated_at ? Item.time(updated_at) : published,
        authors: Array(authors).map { |a| Item.line(a) }.reject(&:empty?).uniq,
        lang: lang.to_s.strip.empty? ? nil : lang.to_s.strip.downcase,
        tags: Array(tags).map { |t| Item.line(t) }.reject(&:empty?).uniq,
        media: Array(media).map { |m| m.to_h.transform_keys(&:to_s) },
        license: license.to_s.strip.empty? ? nil : license.to_s.strip,
        extra: extra.to_h.transform_keys(&:to_s)
      )
    end

    # The item as the wire format writes it: camelCase keys, ISO 8601 times
    # in UTC, +source+ as <tt>{ "key", "label" }</tt>.
    def to_wire
      {
        "id" => id, "kind" => kind, "source" => { "key" => source, "label" => source_label },
        "title" => title, "summary" => summary, "url" => url,
        "publishedAt" => published_at.utc.iso8601, "updatedAt" => updated_at.utc.iso8601,
        "authors" => authors.map { |name| { "name" => name } }, "lang" => lang, "tags" => tags,
        "media" => media, "license" => license, "extra" => extra
      }
    end

    # The item read back from #to_wire output (a Hash with String keys).
    def self.from_wire(hash)
      source = hash["source"] || {}
      new(
        id: hash["id"], kind: hash["kind"], source: source["key"], source_label: source["label"],
        title: hash["title"], summary: hash["summary"], url: hash["url"],
        published_at: hash["publishedAt"], updated_at: hash["updatedAt"],
        authors: Array(hash["authors"]).map { |a| a.is_a?(Hash) ? a["name"] : a },
        lang: hash["lang"], tags: hash["tags"], media: hash["media"], license: hash["license"], extra: hash["extra"]
      )
    end

    # +value+ as a Time: a Time as it is, a String parsed (ISO 8601, RFC 2822
    # or anything Time.parse reads). Raises SubspaceRelay::InvalidItem when
    # unreadable.
    def self.time(value)
      return value.utc if value.is_a?(Time)

      Time.parse(value.to_s).utc
    rescue ArgumentError
      raise InvalidItem, "unreadable time: #{value.to_s[0, 40]}"
    end

    # +value+ as one line of plain text (see SubspaceRelay::Text.plain).
    def self.line(value)
      Text.plain(value.to_s)
    end

    # Whether the item is the same content as +other+ (every field but the
    # times compared), so storing it again changes nothing.
    def same_content?(other)
      other && to_wire.except("updatedAt") == other.to_wire.except("updatedAt")
    end
  end
end
