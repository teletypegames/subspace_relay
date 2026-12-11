# frozen_string_literal: true

module SubspaceRelay
  module Extensions
    # WarpEngine catalog feeds (+we:+): a release or a new software of a
    # WarpEngine catalog, with its structured fields in +extra+.
    #
    # Reads +we:kind+ (+release+ or +software+), +we:software+,
    # +we:version+, +we:channel+ and every +we:platform+.
    class WarpEngine < Extension
      # The namespace of the WarpEngine catalog feed.
      NAMESPACE = "https://teletypegames.org/ns/warp-engine"

      # NAMESPACE.
      def namespace = NAMESPACE

      # Sets +kind+ from +we:kind+ and fills +extra+ +software+, +version+,
      # +channel+ and +platforms+; the platforms are added to the tags.
      def apply(entry, fields)
        kind = child_text(entry, "kind")
        fields[:kind] = kind if %w[release software].include?(kind)
        { "software" => "software", "version" => "version", "channel" => "channel" }.each do |name, key|
          value = child_text(entry, name)
          fields[:extra][key] = value if value
        end
        platforms = child_texts(entry, "platform")
        return if platforms.empty?

        fields[:extra]["platforms"] = platforms
        fields[:tags] = (fields[:tags] + platforms).uniq
      end
    end
  end
end
