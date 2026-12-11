# frozen_string_literal: true

require "cgi"

module SubspaceRelay
  # Plain-text helpers for what a feed hands over: HTML fragments turned into
  # one clean line of text that a web page, a terminal or a Commodore 64 can
  # show as it is.
  module Text
    # Characters that never reach an item: C0 and C1 control characters
    # (tab and newline included, they are folded into spaces) and DEL.
    CONTROL = /[\u0000-\u001f\u007f-\u009f]/

    # Block-level tags whose end is a word break.
    BREAKS = %r{<\s*(?:br|/p|/div|/li|/h[1-6]|/tr|/blockquote)[^>]*>}i

    module_function

    # The text of the HTML fragment +html+: tags dropped, entities decoded,
    # control characters removed and whitespace folded to single spaces.
    # Returns an empty string for +nil+.
    #
    #   SubspaceRelay::Text.plain("<p>Fish &amp; <b>chips</b></p>")  # => "Fish & chips"
    def plain(html)
      return "" if html.nil?

      text = html.to_s
        .gsub(%r{<(script|style)[^>]*>.*?</\1>}im, " ")
        .gsub(BREAKS, " ")
        .gsub(/<[^>]*>/, "")
      CGI.unescapeHTML(text).gsub(CONTROL, " ").gsub(/[[:space:]]+/, " ").strip
    end

    # +text+ cut to at most +limit+ characters on a word boundary, with an
    # ellipsis when anything was cut.
    def truncate(text, limit)
      return text if text.length <= limit

      cut = text[0, limit - 1]
      space = cut.rindex(" ")
      cut = cut[0, space] if space && space > limit / 2
      "#{cut.rstrip}…"
    end

    # The plain text of +html+ cut to +limit+ characters (see #plain and
    # #truncate).
    def summary(html, limit)
      truncate(plain(html), limit)
    end
  end
end
