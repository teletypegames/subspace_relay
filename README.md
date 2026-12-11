# SubspaceRelay

Weaves RSS and Atom feeds into one chronological stream of content, and serves
named views of it as JSON, JSON Feed 1.1 and Atom.

Every source is a feed. SubspaceRelay reads RSS 0.9x/2.0, RSS 1.0 (RDF) and
Atom 1.0, turns every entry into an *item* of one shape, keeps the items in a
store, and lets a host page, a terminal or another relay read them back in
order, newest first.

- Source: the `libs/ruby/subspace_relay` folder of the teletypegames monorepo.
  [engines/subspace_relay](https://git.teletypegames.org/engines/subspace_relay)
  is its read-only mirror; open changes in the monorepo.
- Gem: the `engines` RubyGems registry of git.teletypegames.org.
- API reference: https://wiki.teletypegames.org/rdoc/subspace_relay/latest/
- Licence: MIT.

## Install

```ruby
source "https://git.teletypegames.org/api/packages/engines/rubygems" do
  gem "subspace_relay"
end
gem "sqlite3" # only for the :sqlite store
```

## Configure

```ruby
require "subspace_relay"

relay = SubspaceRelay.configure do
  title "Example news"
  link  "https://example.org/news"
  store :sqlite, path: "relay.sqlite3"

  feed "blog",    "https://example.org/blog/feed.atom", kind: :post,  every: 600
  feed "videos",  "https://www.youtube.com/feeds/videos.xml?channel_id=UC…", kind: :video
  feed "planet",  "https://planet.example/rss.xml", label: "Planet", lang: "en", tags: %w[community]

  stream :all
  stream :games, kinds: %i[release software]
  stream :art,   kinds: %i[artwork]
  stream :music, kinds: %i[track]
end
```

- `feed KEY, URL` — `kind:` for entries no extension claims (default
  `article`), `label:` for people, `every:` seconds between fetches (default
  1800), `lang:` for entries that do not say, `tags:` added to every item,
  `extensions:` to replace the default ones.
- `store` — `:memory`, `:sqlite` (`path:`), or any object with the methods of
  `SubspaceRelay::Stores::Memory` (a host can keep the items in its own
  database).
- `http` — the fetch limits: `max_bytes:` (4 MiB), `redirects:` (4),
  `timeout:` (15 s), `user_agent:`.
- `stream NAME` — `kinds:` and `sources:` narrow it, `title:` names it.
- `source OBJ` — any `SubspaceRelay::Source` subclass, for content that has no
  feed.

## Run

```ruby
relay.tick                 # fetch every source that is due; call it from a job every minute
relay.page(stream: :games, lang: "hu", limit: 20).items
relay.status               # per source: items, last success, last error, failures
```

A source is fetched when its interval has passed. The fetch is conditional
(`ETag`, `Last-Modified`), so an unchanged feed costs a 304. A failing source
does not stop the others and keeps its old items; its wait doubles with every
failure, up to six hours.

Without a host, `bin/subspace-relay CONFIG.rb [SECONDS]` runs a configuration
file (the body of the `configure` block) in a loop.

## Serve

`SubspaceRelay::Web` is a Rack app; mount it anywhere:

```ruby
mount SubspaceRelay::Web.new(relay) => "/relay"   # Rails routes
```

| Path | Answer |
|---|---|
| `GET /v1/items` | a page of items; `stream`, `kinds`, `sources` (comma lists), `lang`, `since` (ISO 8601), `after` (the `next` of the previous page), `limit` (≤ 200) |
| `GET /v1/items/:id` | one item |
| `GET /v1/streams` | the streams with their feed addresses |
| `GET /v1/sources` | the fetch state of every source |
| `GET /feeds/:stream.atom` | the stream as Atom 1.0 (`lang`) |
| `GET /feeds/:stream.json` | the stream as JSON Feed 1.1 (`lang`) |
| `GET /health` | `ok` and the number of sources |

The JSON answer is an envelope: `{"relay": 1, "items": [...], "next": "…"}`.

## The item

| Field | |
|---|---|
| `id` | `<source>:<native id>`, stable |
| `kind` | `release`, `software`, `post`, `artwork`, `track`, `video` or `article` |
| `source` | `{ "key", "label" }` |
| `title` | one line of plain text |
| `summary` | plain text, at most 500 characters |
| `url` | where the content lives |
| `publishedAt`, `updatedAt` | ISO 8601, UTC; the stream is ordered by `publishedAt` |
| `authors` | `[{ "name" }]` |
| `lang` | the language the source gave, or `null`; a `lang` filter lets unknown ones through |
| `tags` | categories, plus the source's tags |
| `media` | images: `[{ "type": "image", "url", "width", "height" }]` |
| `license` | or `null` |
| `extra` | fields of the kind, from the extensions |

HTML in a feed is turned into plain text, control characters are removed.

## Extensions

An extension reads one XML namespace of an entry and fills the item's fields.
The default ones:

| Namespace | Sets |
|---|---|
| Media RSS `http://search.yahoo.com/mrss/` | the thumbnail as an image, the description as a missing summary |
| iTunes podcast `http://www.itunes.com/dtds/podcast-1.0.dtd` | the episode image as the first image, `extra.duration` in seconds, the summary as a missing summary |
| YouTube `http://www.youtube.com/xml/schemas/2015` | `kind: video`, `extra.videoId`, `extra.channelId` |
| WarpEngine `https://teletypegames.org/ns/warp-engine` | `we:kind` (`release`/`software`), `extra.software`, `version`, `channel`, `platforms` (also as tags) |
| Pixelia `https://teletypegames.org/ns/pixelia` | `kind: artwork`, `extra.width`, `height`, `face`, and `data`: the link of type `application/vnd.ttg.pixelia+json` to the raw cells |

Write your own by subclassing `SubspaceRelay::Extension` (`namespace` and
`apply(entry, fields)`) and passing it in `extensions:`.

## Safety

The relay fetches only the addresses in its configuration, only over `http`
and `https`, with a deadline, a size limit and a bounded number of redirects.
It never follows links found inside a feed.

## Development

```sh
bundle install
bundle exec rspec
bundle exec rubocop
rdoc -C lib    # must print 100.00% documented
```

Every change raises `lib/subspace_relay/version.rb` (the monorepo's pre-commit
hook and CI check it). A release is the `subspace_relay-vX.Y.Z` tag on the
monorepo: CI pushes the mirror's `vX.Y.Z` tag, the gem and the RDoc.
