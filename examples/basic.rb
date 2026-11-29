require "hybrid_scraper"

client = HybridScraper.client
result = client.fetch("https://example.com", selector: "h1")

puts "Mode: #{result.mode}"
puts "Titles: #{result.css("h1").map(&:text).inspect}"