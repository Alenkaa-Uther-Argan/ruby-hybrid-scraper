require "spec_helper"

RSpec.describe HybridScraper::UrlValidator do
  it "accepts valid https url" do
    expect(described_class.validate!("https://example.com/x")).to be(true)
  end

  it "rejects non-http schemes" do
    expect { described_class.validate!("ftp://example.com") }.to raise_error(HybridScraper::Error)
  end

  it "rejects localhost" do
    expect { described_class.validate!("http://localhost/x") }.to raise_error(HybridScraper::Error)
  end
end