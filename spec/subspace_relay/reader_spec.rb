# frozen_string_literal: true

RSpec.describe SubspaceRelay::Feed::Reader do
  it "reads RSS 2.0 with its enclosure, author, category and language" do
    doc = described_class.parse(fixture("rss2.xml"))
    entry = doc.entries.first
    expect(doc).to have_attributes(title: "Example blog", lang: "en-us")
    expect(entry).to have_attributes(id: "post-1", title: "Fish & chips", authors: [ "Ada" ], categories: [ "food" ],
                                     url: "https://example.org/fish", lang: "en-us")
    expect(entry.published).to eq(Time.utc(2026, 12, 10, 10))
    expect(entry.links_for("enclosure").first.href).to eq("https://example.org/fish.png")
  end

  it "reads RSS 1.0 (RDF)" do
    doc = described_class.parse(fixture("rdf.xml"))
    expect(doc.entries.first).to have_attributes(title: "Első", url: "https://example.org/a", lang: "hu",
                                                 published: Time.utc(2026, 12, 9, 8))
  end

  it "reads Atom with typed links" do
    entry = described_class.parse(fixture("pixelia.atom")).entries.first
    expect(entry.url).to eq("https://games.example/pixelia/art/42")
    expect(entry.links.map(&:type)).to include("application/vnd.ttg.pixelia+json")
  end

  it "refuses what is not a feed" do
    expect { described_class.parse("<html/>") }.to raise_error(SubspaceRelay::Unreadable)
    expect { described_class.parse("not xml <") }.to raise_error(SubspaceRelay::Unreadable)
  end
end
