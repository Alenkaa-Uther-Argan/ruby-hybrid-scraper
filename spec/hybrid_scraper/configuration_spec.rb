require "spec_helper"

RSpec.describe HybridScraper::Configuration do
  it "has sensible defaults" do
    c = described_class.new
    expect(c.timeout).to eq(30)
    expect(c.retries).to eq(3)
    expect(c.respect_robots).to be(false)
  end
end