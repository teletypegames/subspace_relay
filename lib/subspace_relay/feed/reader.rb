# frozen_string_literal: true

require "rexml/document"
require "time"

module SubspaceRelay
  # Reading feeds: the parser and what it returns.
  module Feed
    # The Atom namespace.
    ATOM = "http://www.w3.org/2005/Atom"

    # The RSS 1.0 (RDF) namespace.
    RSS1 = "http://purl.org/rss/1.0/"

    # The Dublin Core elements namespace (+dc:date+, +dc:creator+).
    DC = "http://purl.org/dc/elements/1.1/"

    # The RSS content module namespace (+content:encoded+).
    CONTENT = "http://purl.org/rss/1.0/modules/content/"

    # One link of an entry.
    #
    # [href]   the address
    # [rel]    the relation, +alternate+ when the feed gives none
    # [type]   the media type or +nil+
    # [title]  the link title or +nil+
    # [length] the size in bytes as the feed says, or +nil+
    Link = Data.define(:href, :rel, :type, :title, :length)

    # One entry of a feed as the parser read it, before it is an item.
    #
    # [element]    the REXML::Element of the entry, for the extensions
    # [id]         the entry id (+guid+ or Atom +id+), or +nil+
    # [title]      the title, HTML allowed
    # [summary]    the summary or description, HTML allowed, or +nil+
    # [content]    the full content, HTML allowed, or +nil+
    # [links]      an Array of Link (RSS +link+ and +enclosure+ included)
    # [published]  a Time or +nil+
    # [updated]    a Time or +nil+
    # [authors]    an Array of String
    # [categories] an Array of String
    # [lang]       the language of the entry or of its feed, or +nil+
    Entry = Data.define(:element, :id, :title, :summary, :content, :links, :published, :updated,
                        :authors, :categories, :lang) do
      # The address of the entry for people: the first +alternate+ link of
      # an HTML or unknown type, else the first link.
      def url
        page = links.find { |l| l.rel == "alternate" && (l.type.nil? || l.type.include?("html")) }
        (page || links.first)&.href
      end

      # The links with relation +rel+ (and media type +type+, when given).
      def links_for(rel, type: nil)
        links.select { |l| l.rel == rel && (type.nil? || l.type == type) }
      end
    end

    # A parsed feed: its +title+, its page +link+, its +lang+ and its
    # +entries+ (an Array of Entry, in feed order).
    Document = Data.define(:title, :link, :lang, :entries)

    # Parses RSS 0.9x/2.0, RSS 1.0 (RDF) and Atom 1.0 into a Document.
    # Pure: no I/O, the body comes from the caller.
    module Reader
      # The most entries read from one feed.
      MAX_ENTRIES = 200

      module_function

      # The Document of the XML +body+. Raises SubspaceRelay::Unreadable when
      # the body is not XML or not a feed.
      def parse(body)
        root = REXML::Document.new(body.to_s).root or raise Unreadable, "not XML"
        case root.name
        when "rss" then rss(child(root, "channel") || raise(Unreadable, "RSS without a channel"), nil)
        when "RDF" then rss(child(root, "channel", RSS1) || root, root)
        when "feed" then atom(root)
        else raise Unreadable, "not a feed: <#{root.name}>"
        end
      rescue REXML::ParseException, REXML::UndefinedNamespaceException => e
        raise Unreadable, "not XML: #{e.message.lines.first.to_s.strip[0, 80]}"
      end

      # The Document of an RSS +channel+; RSS 1.0 keeps its items in +rdf+
      # next to the channel.
      def rss(channel, rdf)
        ns = rdf ? RSS1 : ""
        lang = text(child(channel, "language", ns)) || text(child(channel, "language", DC))
        items = children(rdf || channel, "item", ns).first(MAX_ENTRIES)
        Document.new(title: text(child(channel, "title", ns)), link: text(child(channel, "link", ns)),
                     lang: lang, entries: items.map { |item| rss_entry(item, ns, lang) })
      end

      # The Entry of an RSS +item+ (+ns+ is the RSS namespace of the feed).
      def rss_entry(item, ns, lang)
        link = text(child(item, "link", ns))
        guid = text(child(item, "guid", ns)) || item.attributes["rdf:about"]
        date = time(text(child(item, "pubDate", ns)) || text(child(item, "date", DC)))
        Entry.new(
          element: item, id: guid || link, title: text(child(item, "title", ns)),
          summary: text(child(item, "description", ns)), content: text(child(item, "encoded", CONTENT)),
          links: [ link && Link.new(href: link, rel: "alternate", type: nil, title: nil, length: nil),
                   *enclosures(item, ns) ].compact,
          published: date, updated: date,
          authors: (children(item, "creator", DC) + children(item, "author", ns)).filter_map { |a| text(a) },
          categories: children(item, "category", ns).filter_map { |c| text(c) }, lang: lang
        )
      end

      # The Document of an Atom +feed+ element.
      def atom(feed)
        lang = feed.attributes["xml:lang"]
        entries = children(feed, "entry", ATOM).first(MAX_ENTRIES)
        Document.new(title: content(child(feed, "title", ATOM)), link: atom_links(feed).first&.href,
                     lang: lang, entries: entries.map { |entry| atom_entry(entry, lang) })
      end

      # The Entry of an Atom +entry+ element.
      def atom_entry(entry, lang)
        updated = time(text(child(entry, "updated", ATOM)))
        Entry.new(
          element: entry, id: text(child(entry, "id", ATOM)), title: content(child(entry, "title", ATOM)),
          summary: content(child(entry, "summary", ATOM)), content: content(child(entry, "content", ATOM)),
          links: atom_links(entry), published: time(text(child(entry, "published", ATOM))) || updated,
          updated: updated,
          authors: children(entry, "author", ATOM).filter_map { |a| text(child(a, "name", ATOM)) },
          categories: children(entry, "category", ATOM).filter_map { |c| c.attributes["label"] || c.attributes["term"] },
          lang: entry.attributes["xml:lang"] || lang
        )
      end

      # The RSS +enclosure+ elements of +item+ as Link with rel +enclosure+.
      def enclosures(item, ns)
        children(item, "enclosure", ns).filter_map do |e|
          href = e.attributes["url"]
          href && Link.new(href: href, rel: "enclosure", type: e.attributes["type"], title: nil,
                           length: e.attributes["length"]&.to_i)
        end
      end

      # The Atom +link+ children of +element+ as Link.
      def atom_links(element)
        children(element, "link", ATOM).filter_map do |l|
          href = l.attributes["href"]
          href && Link.new(href: href, rel: l.attributes["rel"] || "alternate", type: l.attributes["type"],
                           title: l.attributes["title"], length: l.attributes["length"]&.to_i)
        end
      end

      # The child elements of +element+ named +name+ in namespace +ns+ (the
      # empty string: no namespace).
      def children(element, name, ns = "")
        return [] unless element

        element.elements.select { |e| e.name == name && e.namespace.to_s == ns }
      end

      # The first of #children, or +nil+.
      def child(element, name, ns = "")
        children(element, name, ns).first
      end

      # The text of +element+ (CDATA included), stripped; +nil+ when empty.
      def text(element)
        return nil unless element

        value = element.texts.map(&:value).join.strip
        value.empty? ? nil : value
      end

      # An Atom text construct: inline XHTML serialised, text and escaped
      # HTML as their text.
      def content(element)
        return nil unless element
        return element.children.map(&:to_s).join.strip if element.attributes["type"] == "xhtml"

        text(element)
      end

      # +raw+ as a UTC Time (RFC 2822, ISO 8601 or what Time.parse reads), or
      # +nil+.
      def time(raw)
        return nil if raw.nil? || raw.strip.empty?

        %i[rfc2822 iso8601 parse].each do |format|
          return Time.public_send(format, raw.strip).utc
        rescue ArgumentError
          next
        end
        nil
      end
    end
  end
end
