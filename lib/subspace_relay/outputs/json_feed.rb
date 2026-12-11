# frozen_string_literal: true

module SubspaceRelay
  module Outputs
    # A JSON Feed 1.1 document of items. Kind, source and the extra fields
    # go under the +_relay+ extension key of every item.
    module JsonFeed
      module_function

      # The JSON Feed (a Hash) of +items+, titled +title+, served at
      # +self_url+, about the page +link+.
      def render(items, title:, self_url:, link: nil)
        {
          "version" => "https://jsonfeed.org/version/1.1", "title" => title,
          "home_page_url" => link, "feed_url" => self_url, "items" => items.map { |item| entry(item) }
        }.compact
      end

      # The JSON Feed item of +item+.
      def entry(item)
        {
          "id" => item.id, "url" => item.url, "title" => item.title,
          "content_text" => item.summary, "summary" => item.summary.empty? ? nil : item.summary,
          "image" => item.media.find { |m| m["type"] == "image" }&.fetch("url", nil),
          "date_published" => item.published_at.utc.iso8601, "date_modified" => item.updated_at.utc.iso8601,
          "authors" => item.authors.empty? ? nil : item.authors.map { |name| { "name" => name } },
          "tags" => item.tags.empty? ? nil : item.tags, "language" => item.lang,
          "_relay" => { "kind" => item.kind, "source" => item.source, "extra" => item.extra }
        }.compact
      end
    end
  end
end
