# frozen_string_literal: true

module SubspaceRelay
  module Extensions
    # YouTube's channel and playlist feeds (+yt:+): the item becomes a
    # +video+ with the video and channel id in +extra+.
    class Youtube < Extension
      # The YouTube feed namespace.
      NAMESPACE = "http://www.youtube.com/xml/schemas/2015"

      # NAMESPACE.
      def namespace = NAMESPACE

      # Sets +kind+ to +video+ and +extra+ +videoId+ and +channelId+.
      def apply(entry, fields)
        fields[:kind] = "video"
        video = child_text(entry, "videoId")
        channel = child_text(entry, "channelId")
        fields[:extra]["videoId"] = video if video
        fields[:extra]["channelId"] = channel if channel
      end
    end
  end
end
