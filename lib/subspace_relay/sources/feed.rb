# frozen_string_literal: true

module SubspaceRelay
  # The sources the gem ships with.
  module Sources
    # An RSS or Atom feed. Every entry becomes an item; the extensions whose
    # namespace the entry uses fill its structured fields.
    class Feed < Source
      # The extensions every feed source uses unless told otherwise.
      DEFAULT_EXTENSIONS = [
        Extensions::Media, Extensions::Itunes, Extensions::Youtube, Extensions::WarpEngine, Extensions::Pixelia
      ].freeze

      # The enclosure media types the item keeps, by media type prefix.
      ENCLOSURE_TYPES = { "image/" => "image", "audio/" => "audio", "video/" => "video" }.freeze

      # The feed address, the kind its entries get when no extension sets
      # one, and the language, tags and extensions of the source.
      attr_reader :url, :kind, :lang, :tags, :extensions

      # A feed source: +key+ and +url+ are required. +kind+ (one of
      # SubspaceRelay::KINDS) is the kind of entries no extension claims,
      # +lang+ the language of entries that do not say, +tags+ added to every
      # item, +extensions+ the SubspaceRelay::Extension classes to apply.
      def initialize(key:, url:, kind: "article", label: nil, interval: 1800, lang: nil, tags: [],
                     extensions: DEFAULT_EXTENSIONS)
        super(key: key, label: label, interval: interval)
        raise ConfigurationError, "feed #{key} has no url" if url.to_s.strip.empty?
        raise ConfigurationError, "feed #{key}: unknown kind #{kind}" unless KINDS.include?(kind.to_s)

        @url = url.to_s
        @kind = kind.to_s
        @lang = lang
        @tags = Array(tags).map(&:to_s)
        @extensions = extensions.map { |e| e.is_a?(Class) ? e.new : e }
      end

      # Fetches the feed (conditionally, with the +etag+ and
      # +last_modified+ of +cursor+) and returns <tt>[items, cursor]</tt>;
      # +items+ is +nil+ on 304. Entries that cannot become an item (no
      # link, no date) are skipped. Raises SubspaceRelay::FetchError or
      # SubspaceRelay::Unreadable.
      def fetch(cursor, http:)
        response = http.get(url, etag: cursor["etag"], last_modified: cursor["lastModified"])
        next_cursor = { "etag" => response.etag, "lastModified" => response.last_modified }.compact
        return [ nil, cursor.merge(next_cursor) ] if response.not_modified?

        document = SubspaceRelay::Feed::Reader.parse(response.body)
        [ document.entries.filter_map { |entry| item(entry, document) }, next_cursor ]
      end

      # The SubspaceRelay::Item of +entry+ (a SubspaceRelay::Feed::Entry of
      # +document+), or +nil+ when it has no address or date.
      def item(entry, document)
        url = entry.url
        published = entry.published || entry.updated
        return nil if url.nil? || published.nil?

        fields = base_fields(entry, document, url, published)
        extensions.each { |extension| extension.apply(entry, fields) if extension.applies_to?(entry) }
        Item.new(**fields)
      rescue InvalidItem
        nil
      end

      private

      def base_fields(entry, document, url, published)
        {
          id: "#{key}:#{entry.id || url}", kind: kind, source: key, source_label: label,
          title: entry.title, summary: Text.summary(entry.summary || entry.content, SUMMARY_LIMIT),
          url: url, published_at: published, updated_at: entry.updated || published,
          authors: entry.authors, lang: entry.lang || document.lang || lang,
          tags: (tags + entry.categories).uniq, media: enclosure_media(entry), license: nil, extra: {}
        }
      end

      def enclosure_media(entry)
        entry.links_for("enclosure").filter_map do |link|
          type = ENCLOSURE_TYPES.find { |prefix, _| link.type.to_s.start_with?(prefix) }&.last
          next unless type

          next { "type" => type, "url" => link.href } if type == "image"

          { "type" => type, "url" => link.href, "mimeType" => link.type, "length" => link.length }.compact
        end
      end
    end
  end
end
