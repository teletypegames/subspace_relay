# frozen_string_literal: true

RSpec.describe SubspaceRelay::Sources::Feed do
  def source(url, **options) = described_class.new(key: "src", url: url, **options)

  it "makes items of an RSS feed and skips entries without a date" do
    http = FakeHttp.new("https://e/rss" => [ 200, fixture("rss2.xml"), "v1" ])
    items, cursor = source("https://e/rss", kind: "post", tags: [ "blog" ]).fetch({}, http: http)
    expect(items.size).to eq(1)
    expect(items.first).to have_attributes(id: "src:post-1", kind: "post", summary: "Hot and crisp.", lang: "en-us",
                                           tags: %w[blog food], authors: [ "Ada" ])
    expect(items.first.media).to eq([ { "type" => "image", "url" => "https://example.org/fish.png" } ])
    expect(cursor).to eq("etag" => "v1")
  end

  it "reads the WarpEngine namespace" do
    http = FakeHttp.new("https://e/we" => [ 200, fixture("warp_engine.atom") ])
    item = source("https://e/we").fetch({}, http: http).first.first
    expect(item.kind).to eq("release")
    expect(item.extra).to eq("software" => "impostor", "version" => "1.2.0", "channel" => "beta",
                             "platforms" => %w[c64 tic80])
    expect(item.tags).to eq(%w[c64 tic80])
    expect(item.lang).to eq("en")
  end

  it "reads the Pixelia namespace with the data link" do
    http = FakeHttp.new("https://e/px" => [ 200, fixture("pixelia.atom") ])
    item = source("https://e/px").fetch({}, http: http).first.first
    expect(item).to have_attributes(kind: "artwork", url: "https://games.example/pixelia/art/42", authors: [ "zero" ])
    expect(item.extra).to eq("width" => 40, "height" => 25, "face" => "petscii",
                             "data" => "https://games.example/pixelia/art/42.json")
  end

  it "reads the iTunes namespace and keeps the audio enclosure" do
    http = FakeHttp.new("https://e/pod" => [ 200, fixture("podcast.rss") ])
    item = source("https://e/pod", kind: "track").fetch({}, http: http).first.first
    expect(item).to have_attributes(kind: "track", summary: "A tune made of square waves.")
    expect(item.media).to eq([
      { "type" => "image", "url" => "https://music.example/chip-tune.png" },
      { "type" => "audio", "url" => "https://music.example/chip-tune.mp3", "mimeType" => "audio/mpeg", "length" => 1_365_272 }
    ])
    expect(item.extra).to eq("duration" => 85)
  end

  it "sends the cursor's validators and reports no change on 304" do
    http = FakeHttp.new("https://e/rss" => [ 304, "", nil ])
    items, cursor = source("https://e/rss").fetch({ "etag" => "v1" }, http: http)
    expect(items).to be_nil
    expect(cursor).to eq("etag" => "v1")
    expect(http.requests.first[:etag]).to eq("v1")
  end

  it "refuses an unknown kind" do
    expect { source("https://e", kind: "podcast") }.to raise_error(SubspaceRelay::ConfigurationError)
  end
end
