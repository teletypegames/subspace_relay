# frozen_string_literal: true

module SubspaceRelay
  module Extensions
    # The iTunes podcast namespace (+itunes:+) of podcast and audio feeds
    # (SoundCloud, most podcast hosts): the episode image becomes the item's
    # first image, the duration goes to +extra+ in seconds and the summary
    # fills an empty one.
    class Itunes < Extension
      # The iTunes podcast namespace.
      NAMESPACE = "http://www.itunes.com/dtds/podcast-1.0.dtd"

      # NAMESPACE.
      def namespace = NAMESPACE

      # Puts +itunes:image+ in front of +fields[:media]+, +itunes:duration+
      # into +extra+ +duration+ and +itunes:summary+ into an empty summary.
      def apply(entry, fields)
        image = children(entry.element, "image").first&.attributes&.[]("href")
        fields[:media].unshift({ "type" => "image", "url" => image }) if image && !image.strip.empty?
        duration = seconds(child_text(entry, "duration"))
        fields[:extra]["duration"] = duration if duration
        summary = child_text(entry, "summary")
        fields[:summary] = summary if summary && fields[:summary].to_s.strip.empty?
      end

      private

      def seconds(text)
        return nil unless text&.match?(/\A\d+(:\d{1,2}){0,2}\z/)

        text.split(":").map(&:to_i).reduce(0) { |sum, part| (sum * 60) + part }
      end
    end
  end
end
