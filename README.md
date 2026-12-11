# SubspaceRelay

A Ruby gem (`subspace_relay`, module `SubspaceRelay`) that weaves RSS and Atom
feeds into one chronological content stream and serves it again as JSON,
JSON Feed, RSS and Atom.

**Status:** planning, no code yet.

**This repository is a read-only mirror.** The gem is developed in the
[teletypegames](https://git.teletypegames.org/services/teletypegames) monorepo
under `libs/ruby/subspace_relay`; CI splits that folder into this repository
and publishes the gem to the forge registry on every `subspace_relay-vX.Y.Z`
tag, the same way as [warp_engine](https://git.teletypegames.org/engines/warp_engine).
Do not commit here: the next split overwrites it.

## Idea

Every source is a feed. Where a source has no feed yet, the source gets one;
the relay itself only reads feeds. A new source is one more feed URL in the
host's configuration.

- **Feed reader**: RSS 2.0, RDF and Atom, with size, redirect and timeout
  limits and HTML-to-text cleaning.
- **Extensions**: one small reader per feed namespace (`media:`, `we:` for
  WarpEngine releases, `pixelia:` for renderable ANSI/PETSCII works) that
  fills structured fields of an item.
- **Item**: one shape for every entry (`id`, `kind`, `source`, `title`,
  `summary`, `url`, `publishedAt`, `updatedAt`, `authors`, `lang`, `tags`,
  `media`, `license`, `extra`), in a versioned envelope (`relay: 1`).
- **Streams**: named filters (`all`, `games`, `art`, `music`…), each with its
  own JSON and feed output.
- **Store and scheduler**: SQLite by default behind an adapter; per-source
  interval, `If-Modified-Since`/ETag, back-off on errors; runs as a thread, as
  a one-off `relay.tick` (cron, a job queue) or as its own process.
- **Outputs**: a Ruby API, JSON, JSON Feed 1.1, RSS 2.0, Atom, and an optional
  Rack app to mount.

The gem is generic: nothing in it knows about a particular site. The host
(for Teletype Games: teletypegames.org) gives the feed URLs and the streams.

```ruby
relay = SubspaceRelay.configure do
  store :sqlite, path: "data/relay.sqlite3"

  feed "warp-engine", "https://teletypegames.org/feeds/releases.atom", every: 300
  feed "ttg-blog", "https://teletypegames.org/blog/feed.atom", kind: :post
  feed "youtube:ttg", "https://www.youtube.com/feeds/videos.xml?channel_id=UC…", kind: :video

  stream :all
  stream :games, kinds: %i[release software]
end
```

The interface above is the planned one and may change before the first
release.
