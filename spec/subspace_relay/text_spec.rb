# frozen_string_literal: true

RSpec.describe SubspaceRelay::Text do
  it "turns HTML into one line of plain text" do
    expect(described_class.plain("<p>Fish &amp; <b>chips</b></p><p>line\ttwo</p><script>x()</script>"))
      .to eq("Fish & chips line two")
  end

  it "cuts on a word boundary with an ellipsis" do
    expect(described_class.truncate("one two three four", 10)).to eq("one two…")
    expect(described_class.truncate("short", 10)).to eq("short")
  end

  it "makes an empty string of nil" do
    expect(described_class.plain(nil)).to eq("")
  end
end
