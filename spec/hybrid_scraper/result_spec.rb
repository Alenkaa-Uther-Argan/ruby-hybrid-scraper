require "spec_helper"

RSpec.describe HybridScraper::Result do
  let(:html) { "<html><body><h1>Title</h1><p class='p'>A</p><p class='p'>B</p></body></html>" }
  subject { described_class.new("https://example.com", html, :static) }

  it "extracts single and multiple values" do
    data = subject.extract(title: "h1", paragraphs: ".p")
    expect(data[:title]).to eq("Title")
    expect(data[:paragraphs]).to eq(["A", "B"])
  end

  it "supports proc extractors" do
    data = subject.extract(count: ->(doc) { doc.css("p").size })
    expect(data[:count]).to eq(2)
  end
end