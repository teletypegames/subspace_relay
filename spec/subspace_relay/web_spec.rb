# frozen_string_literal: true

require "rack/mock"

RSpec.describe SubspaceRelay::Web do
  let(:relay) do
    SubspaceRelay.configure do
      title "Test"
      link "https://e/"
      stream :all
      stream :art, title: "Art", kinds: %i[artwork]
    end
  end
  let(:app) { Rack::MockRequest.new(described_class.new(relay)) }

  before do
    relay.store.upsert(SubspaceRelay::Item.new(id: "a:1", kind: "artwork", source: "a", title: "Sunset",
                                               url: "https://e/1", published_at: "2026-12-11T09:00:00Z", lang: "hu"))
    relay.store.upsert(SubspaceRelay::Item.new(id: "b:2", kind: "post", source: "b", title: "Hello",
                                               url: "https://e/2", published_at: "2026-12-10T09:00:00Z", lang: "en"))
  end

  def json(path) = JSON.parse(app.get(path).body)

  it "serves a page of items in the envelope" do
    body = json("/v1/items?limit=1")
    expect(body).to include("relay" => 1)
    expect(body["items"].map { |i| i["id"] }).to eq(%w[a:1])
    expect(json("/v1/items?after=#{body['next']}")["items"].map { |i| i["id"] }).to eq(%w[b:2])
    expect(json("/v1/items?kinds=post")["items"].size).to eq(1)
    expect(json("/v1/items?lang=en")["items"].map { |i| i["id"] }).to eq(%w[b:2])
  end

  it "serves one item, the streams and the sources" do
    expect(json("/v1/items/a:1")["item"]["title"]).to eq("Sunset")
    expect(app.get("/v1/items/x:9").status).to eq(404)
    expect(json("/v1/streams")["streams"].map { |s| s["atom"] }).to eq(%w[http://example.org/feeds/all.atom http://example.org/feeds/art.atom])
    expect(json("/v1/sources")["sources"]).to eq([])
  end

  it "serves a stream as Atom that reads back" do
    response = app.get("/feeds/art.atom")
    expect(response.content_type).to start_with("application/atom+xml")
    doc = SubspaceRelay::Feed::Reader.parse(response.body)
    expect(doc.title).to eq("Test — Art")
    expect(doc.entries.map(&:title)).to eq(%w[Sunset])
  end

  it "serves a stream as JSON Feed" do
    body = json("/feeds/all.json")
    expect(body["version"]).to eq("https://jsonfeed.org/version/1.1")
    expect(body["items"].first).to include("id" => "a:1", "_relay" => include("kind" => "artwork"))
  end

  it "answers 400 for bad input, 404 for unknown paths and 405 for writes" do
    expect(app.get("/v1/items?stream=nope").status).to eq(400)
    expect(app.get("/v1/items?since=yesterday").status).to eq(400)
    expect(app.get("/v1/items?after=zz").status).to eq(400)
    expect(app.get("/feeds/nope.atom").status).to eq(404)
    expect(app.get("/nope").status).to eq(404)
    expect(app.post("/v1/items").status).to eq(405)
  end
end
