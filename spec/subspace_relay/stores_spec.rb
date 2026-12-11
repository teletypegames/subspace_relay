# frozen_string_literal: true

RSpec.shared_examples "a store" do
  def item(id, at, **attrs)
    SubspaceRelay::Item.new(id: id, source: attrs.delete(:source) || "s", title: id, url: "https://e/#{id}",
                            published_at: at, **attrs)
  end

  it "upserts and tells what happened" do
    a = item("s:a", "2026-12-01T00:00:00Z")
    expect(store.upsert(a)).to eq(:created)
    expect(store.upsert(a)).to eq(:unchanged)
    expect(store.upsert(item("s:a", "2026-12-01T00:00:00Z", summary: "new"))).to eq(:updated)
    expect(store.find("s:a").summary).to eq("new")
    expect(store.count("s")).to eq(1)
  end

  it "filters and pages in order" do
    store.upsert(item("s:1", "2026-12-01T00:00:00Z", kind: "post", lang: "hu"))
    store.upsert(item("s:2", "2026-12-02T00:00:00Z", kind: "video", lang: "en"))
    store.upsert(item("s:3", "2026-12-03T00:00:00Z", kind: "post"))
    store.upsert(item("t:4", "2026-12-03T00:00:00Z", kind: "post", source: "t"))
    ids = ->(**q) { store.page(SubspaceRelay::Query.new(**q)).items.map(&:id) }
    expect(ids.call).to eq(%w[t:4 s:3 s:2 s:1])
    expect(ids.call(kinds: %w[post])).to eq(%w[t:4 s:3 s:1])
    expect(ids.call(lang: "hu")).to eq(%w[t:4 s:3 s:1])
    expect(ids.call(sources: %w[s], since: Time.utc(2026, 12, 1, 12))).to eq(%w[s:3 s:2])
    page = store.page(SubspaceRelay::Query.new(limit: 2))
    expect(page.items.map(&:id)).to eq(%w[t:4 s:3])
    expect(ids.call(before: page.next_position)).to eq(%w[s:2 s:1])
  end

  it "keeps cursors and logs" do
    expect(store.cursor("s")).to eq({})
    store.save_cursor("s", { "etag" => "x" })
    store.save_log("s", { "failures" => 2 })
    expect(store.cursor("s")).to eq("etag" => "x")
    expect(store.log("s")).to eq("failures" => 2)
  end
end

RSpec.describe SubspaceRelay::Stores::Memory do
  let(:store) { described_class.new }

  it_behaves_like "a store"
end

RSpec.describe SubspaceRelay::Stores::Sqlite do
  let(:dir) { Dir.mktmpdir }
  let(:store) { described_class.new(path: File.join(dir, "relay.sqlite3")) }

  after { FileUtils.remove_entry(dir) }

  it_behaves_like "a store"
end
