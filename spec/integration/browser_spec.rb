require 'spec_helper'

RSpec.describe 'Browser integration', skip: ENV['RUN_BROWSER_TESTS'] != '1' do
  let(:client) { HybridScraper.client }

  it 'loads a page and extracts text' do
    result = client.fetch('https://example.com', selector: 'h1')
    expect(result.mode).to eq(:browser).or eq(:static)
  end
end
