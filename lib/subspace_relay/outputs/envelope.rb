# frozen_string_literal: true

module SubspaceRelay
  # The version of the wire format; it rises when the shape of an item or
  # of the envelope changes.
  WIRE_VERSION = 1

  module Outputs
    # The relay's own JSON answer: a page of items in an envelope.
    module Envelope
      module_function

      # The envelope (a Hash) of +page+ (a SubspaceRelay::Page):
      # <tt>{ "relay" => WIRE_VERSION, "items" => [...], "next" => token or nil }</tt>.
      def render(page)
        { "relay" => WIRE_VERSION, "items" => page.items.map(&:to_wire), "next" => page.next_position&.token }
      end
    end
  end
end
