# frozen_string_literal: true

module SubspaceRelay
  # The extensions the gem ships with.
  module Extensions
    # Media RSS (+media:+): the thumbnail becomes an image of the item, the
    # description fills an empty summary. YouTube, Vimeo and many podcast
    # and gallery feeds use it.
    class Media < Extension
      # The Media RSS namespace.
      NAMESPACE = "http://search.yahoo.com/mrss/"

      # NAMESPACE.
      def namespace = NAMESPACE

      # Adds the first thumbnail (inside +media:group+ or directly in the
      # entry) to +fields[:media]+ and the description to an empty summary.
      def apply(entry, fields)
        scope = children(entry.element, "group").first || entry.element
        thumbnail = children(scope, "thumbnail").first
        if thumbnail&.attributes&.[]("url")
          fields[:media] << { "type" => "image", "url" => thumbnail.attributes["url"],
                              "width" => thumbnail.attributes["width"]&.to_i,
                              "height" => thumbnail.attributes["height"]&.to_i }.compact
        end
        description = child_text(scope, "description")
        fields[:summary] = description if description && fields[:summary].to_s.strip.empty?
      end
    end
  end
end
