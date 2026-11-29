require "spec_helper"
require "tmpdir"

RSpec.describe HybridScraper::Exporter do
  it "exports csv" do
    rows = [{ title: "A", price: "1" }, { title: "B", price: "2" }]
    path = File.join(Dir.tmpdir, "out.csv")
    described_class.to_csv(rows, path)
    content = File.read(path)
    expect(content).to include("title,price")
    expect(content).to include("A,1")
  end
end