require "spec_helper"

RSpec.describe HybridScraper::Client do
  let(:client) { described_class.new }

  it "fetches static html" do
    stub_request(:get, "https://example.com/").to_return(status: 200, body: "<h1>Hello</h1>")
    result = client.fetch("https://example.com/")
    expect(result.mode).to eq(:static)
    expect(result.css("h1").text).to eq("Hello")
  end

  it "follows redirects with validation" do
    stub_request(:get, "https://example.com/").to_return(status: 302, headers: { "Location" => "https://example.com/new" })
    stub_request(:get, "https://example.com/new").to_return(status: 200, body: "<h1>New</h1>")
    result = client.fetch("https://example.com/")
    expect(result.css("h1").text).to eq("New")
  end

  it "retries on failure" do
    stub_request(:get, "https://example.com/").to_return(status: 500).then.to_return(status: 200, body: "<h1>OK</h1>")
    result = client.fetch("https://example.com/")
    expect(result.css("h1").text).to eq("OK")
  end
end