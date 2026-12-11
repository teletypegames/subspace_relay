# frozen_string_literal: true

RSpec.describe SubspaceRelay::Item do
  let(:attrs) do
    { id: "blog:1", source: "blog", title: "<b>Hi</b>", url: "https://example.org/1",
      published_at: "2026-12-10T10:00:00Z" }
  end

  it "cleans its fields and fills the defaults" do
    item = described_class.new(**attrs, kind: "nonsense", summary: "x" * 600, lang: "EN")
    expect(item).to have_attributes(title: "Hi", kind: "article", lang: "en", source_label: "blog",
                                    updated_at: item.published_at)
    expect(item.summary.length).to be <= SubspaceRelay::SUMMARY_LIMIT
  end

  it "survives the wire format" do
    item = described_class.new(**attrs, kind: "post", tags: [ "a" ], extra: { "x" => 1 })
    wire = item.to_wire
    expect(wire).to include("publishedAt" => "2026-12-10T10:00:00Z", "source" => { "key" => "blog", "label" => "blog" })
    expect(described_class.from_wire(JSON.parse(JSON.generate(wire)))).to eq(item)
  end

  it "refuses an item without the required fields" do
    expect { described_class.new(**attrs, url: "") }.to raise_error(SubspaceRelay::InvalidItem)
    expect { described_class.new(**attrs, published_at: "not a time") }.to raise_error(SubspaceRelay::InvalidItem)
  end
end
