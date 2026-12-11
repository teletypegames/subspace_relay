# frozen_string_literal: true

RSpec.describe SubspaceRelay::Relay do
  let(:responses) do
    { "https://e/rss" => [ 200, fixture("rss2.xml") ], "https://e/we" => [ 200, fixture("warp_engine.atom") ],
      "https://e/px" => [ 200, fixture("pixelia.atom") ] }
  end
  let(:http) { FakeHttp.new(responses) }
  let(:relay) do
    client = http
    SubspaceRelay.configure do
      title "Test"
      store :memory
      feed "blog", "https://e/rss", kind: :post, every: 600
      feed "we", "https://e/we", every: 600
      feed "art", "https://e/px", every: 600
      stream :all
      stream :games, kinds: %i[release software]
      stream :music, kinds: %i[track]
    end.tap { |r| r.instance_variable_set(:@http, client) }
  end
  let(:now) { Time.utc(2026, 12, 11, 12) }

  it "fetches due sources and orders the stream newest first" do
    expect(relay.tick(now: now).values).to all(include("created" => 1))
    expect(relay.page(stream: :all).items.map(&:source)).to eq(%w[art we blog])
    expect(relay.page(stream: :games).items.map(&:kind)).to eq(%w[release])
    expect(relay.page(stream: :music).items).to be_empty
  end

  it "pages with the next token" do
    relay.tick(now: now)
    first = relay.page(limit: 2)
    expect(first.items.size).to eq(2)
    second = relay.page(limit: 2, after: first.next_position.token)
    expect(second.items.map(&:source)).to eq(%w[blog])
    expect(second.next_position).to be_nil
  end

  it "keeps the others going when a source fails and backs off" do
    responses["https://e/we"] = SubspaceRelay::FetchError.new("HTTP 500")
    result = relay.tick(now: now)
    expect(result["we"]).to eq("error" => "HTTP 500")
    expect(relay.status.find { |s| s["key"] == "we" }).to include("failures" => 1, "lastError" => "HTTP 500")
    expect(relay.tick(now: now + 700).keys).not_to include("we")
    expect(relay.tick(now: now + 1300).keys).to include("we")
  end

  it "does not fetch again before the interval" do
    relay.tick(now: now)
    expect(relay.tick(now: now + 60)).to be_empty
    expect(relay.tick(now: now + 600).keys).to eq(%w[blog we art])
  end

  it "rejects an unknown stream and a duplicate source" do
    expect { relay.page(stream: :nope) }.to raise_error(SubspaceRelay::Error)
    expect { relay.add_source(SubspaceRelay::Sources::Feed.new(key: "blog", url: "https://x")) }
      .to raise_error(SubspaceRelay::ConfigurationError)
  end
end
