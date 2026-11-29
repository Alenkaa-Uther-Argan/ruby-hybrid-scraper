require "spec_helper"

RSpec.describe HybridScraper::Robots do
  let(:body) { "User-agent: *\nDisallow: /private/\nAllow: /private/public\n" }

  it "blocks disallowed path" do
    result = described_class.evaluate(body, URI.parse("https://example.com/private/foo"), "*")
    expect(result).to be(false)
  end

  it "allows allowed path" do
    result = described_class.evaluate(body, URI.parse("https://example.com/private/public"), "*")
    expect(result).to be(true)
  end
end