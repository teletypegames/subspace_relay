# frozen_string_literal: true

require_relative "subspace_relay/version"
require_relative "subspace_relay/errors"
require_relative "subspace_relay/text"
require_relative "subspace_relay/item"
require_relative "subspace_relay/http_client"
require_relative "subspace_relay/feed/reader"
require_relative "subspace_relay/extension"
require_relative "subspace_relay/extensions/media"
require_relative "subspace_relay/extensions/itunes"
require_relative "subspace_relay/extensions/youtube"
require_relative "subspace_relay/extensions/warp_engine"
require_relative "subspace_relay/extensions/pixelia"
require_relative "subspace_relay/source"
require_relative "subspace_relay/sources/feed"
require_relative "subspace_relay/stream"
require_relative "subspace_relay/query"
require_relative "subspace_relay/stores/memory"
require_relative "subspace_relay/stores/sqlite"
require_relative "subspace_relay/outputs/envelope"
require_relative "subspace_relay/outputs/atom"
require_relative "subspace_relay/outputs/json_feed"
require_relative "subspace_relay/relay"
require_relative "subspace_relay/builder"

# SubspaceRelay weaves RSS and Atom feeds into one chronological stream of
# items and serves named streams of it as JSON, JSON Feed and Atom.
#
# See SubspaceRelay.configure for the configuration language,
# SubspaceRelay::Relay for running it and SubspaceRelay::Web for serving it.
module SubspaceRelay
  # A SubspaceRelay::Relay configured by the block, which is evaluated with
  # the words of SubspaceRelay::Relay::Builder (+title+, +link+, +store+,
  # +http+, +feed+, +source+, +stream+).
  def self.configure(&block)
    builder = Relay::Builder.new
    builder.instance_eval(&block) if block
    builder.build
  end

  autoload :Web, File.expand_path("subspace_relay/web", __dir__)
end
