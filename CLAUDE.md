# CLAUDE.md

SubspaceRelay: a generic Ruby gem that reads RSS/Atom feeds into one
chronological stream of items and serves it (JSON, JSON Feed, Atom, Rack app).
`README.md` is the user guide; the API reference is the RDoc published to
https://wiki.teletypegames.org/rdoc/subspace_relay/latest/ on every
`subspace_relay-vX.Y.Z` tag.

- **Generic only.** Nothing here knows about Teletype Games: no TTG address,
  channel, feed list or page. The host (`apps/api`) configures the relay.
  Namespaces (`we:`, `pixelia:`) are open formats any feed may use.
- **Every source is a feed.** A new content type gets a feed on its own side
  and, if it carries structured fields, an `Extension`; a `Source` subclass is
  the fallback for content that can have no feed.
- **RDoc above every definition** (100%, CI gate: `rdoc -C lib`), RDoc markup,
  no comments in method bodies (the teletypegames rule).
- Errors are `SubspaceRelay::Error` subclasses; nothing rescues
  `StandardError`.
- No runtime dependencies beyond `rack` and `rexml`; `sqlite3` is optional and
  loaded by `Stores::Sqlite` only.
- Every change raises `lib/subspace_relay/version.rb`
  (`script/warp_engine_version_check.rb --gem subspace_relay`).
- Check before committing:

    bundle exec rspec && bundle exec rubocop && rdoc -C lib
