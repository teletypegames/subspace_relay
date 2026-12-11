# frozen_string_literal: true

require "json"
require "rexml/document"

module SubspaceRelay
  # The formats a stream is served in.
  module Outputs
    # An Atom 1.0 feed of items. Kind, source and the extra fields travel in
    # the +relay:+ namespace, so another relay reads them back.
    module Atom
      # The namespace of the relay's own Atom elements.
      NAMESPACE = "https://teletypegames.org/ns/subspace-relay"

      module_function

      # The Atom document (a String) of +items+, titled +title+, with feed
      # id and +rel="self"+ address +self_url+ and page address +link+.
      def render(items, title:, self_url:, link: nil)
        doc = REXML::Document.new
        doc << REXML::XMLDecl.new("1.0", "UTF-8")
        feed = doc.add_element("feed", "xmlns" => Feed::ATOM, "xmlns:relay" => NAMESPACE)
        feed.add_element("id").text = self_url
        feed.add_element("title").text = title
        feed.add_element("updated").text = (items.map(&:updated_at).max || Time.at(0)).utc.iso8601
        feed.add_element("generator", "version" => VERSION).text = "SubspaceRelay"
        feed.add_element("link", "rel" => "self", "type" => "application/atom+xml", "href" => self_url)
        feed.add_element("link", "rel" => "alternate", "type" => "text/html", "href" => link) if link
        items.each { |item| entry(feed, item) }
        out = +""
        doc.write(output: out)
        out
      end

      # Adds the +entry+ element of +item+ to +feed+.
      def entry(feed, item)
        e = feed.add_element("entry")
        e.add_element("id").text = item.id
        e.add_element("title").text = item.title
        e.add_element("link", "rel" => "alternate", "href" => item.url)
        e.add_element("published").text = item.published_at.utc.iso8601
        e.add_element("updated").text = item.updated_at.utc.iso8601
        e.add_element("summary").text = item.summary unless item.summary.empty?
        item.authors.each { |name| e.add_element("author").add_element("name").text = name }
        item.tags.each { |tag| e.add_element("category", "term" => tag) }
        item.media.each do |m|
          e.add_element("link", { "rel" => "enclosure", "href" => m["url"], "type" => m["mime"] }.compact) if m["url"]
        end
        e.add_attribute("xml:lang", item.lang) if item.lang
        e.add_element("relay:kind").text = item.kind
        e.add_element("relay:source", "label" => item.source_label).text = item.source
        e.add_element("relay:extra").text = JSON.generate(item.extra) unless item.extra.empty?
      end
    end
  end
end
