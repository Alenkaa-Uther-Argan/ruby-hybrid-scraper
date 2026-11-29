require "spec_helper"

RSpec.describe HybridScraper::UserAgent do
  it "uses defaults when no custom agents" do
    config = HybridScraper::Configuration.new
    agent = described_class.pick(config)
    expect(described_class::DEFAULTS).to include(agent)
  end

  it "uses custom agents" do
    config = HybridScraper::Configuration.new
    config.user_agents = ["CustomAgent/1.0"]
    expect(described_class.pick(config)).to eq("CustomAgent/1.0")
  end
end