# frozen_string_literal: true

module SubspaceRelay
  module Extensions
    # Text-art works (+pixelia:+): an ANSI or PETSCII picture made of
    # character cells. The entry links to the raw cells with the media type
    # DATA_TYPE; the reader of the stream renders the work from there.
    class Pixelia < Extension
      # The namespace of text-art feeds.
      NAMESPACE = "https://teletypegames.org/ns/pixelia"

      # The media type of the link to the raw cells of a work.
      DATA_TYPE = "application/vnd.ttg.pixelia+json"

      # NAMESPACE.
      def namespace = NAMESPACE

      # Sets +kind+ to +artwork+ and +extra+ +width+, +height+, +face+
      # (+ansi+ or +petscii+) and +data+ (the address of the raw cells).
      def apply(entry, fields)
        fields[:kind] = "artwork"
        %w[width height].each do |name|
          value = child_text(entry, name)
          fields[:extra][name] = value.to_i if value
        end
        face = child_text(entry, "face")
        fields[:extra]["face"] = face if face
        data = entry.links.find { |l| l.type == DATA_TYPE }
        fields[:extra]["data"] = data.href if data
      end
    end
  end
end
