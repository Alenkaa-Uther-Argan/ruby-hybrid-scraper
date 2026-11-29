# HybridScraper

A Ruby library for web scraping that uses **fast static HTTP requests first** and falls back to a **headless browser** only when JavaScript rendering is required.

## Installation

```bash
gem install hybrid_scraper
# optional, for JS fallback:
gem install ferrum
```

Or in your `Gemfile`:

```ruby
gem "hybrid_scraper"
gem "ferrum" # optional
```

## Usage

### Basic fetch

```ruby
require "hybrid_scraper"

client = HybridScraper.client
result = client.fetch("https://example.com")

puts result.mode   # :static or :browser
puts result.css("h1").map(&:text)
```

### Force browser fallback with a selector

```ruby
result = client.fetch("https://example.com", selector: ".product-price")
# If .product-price is missing in static HTML, Ferrum is used.
```

### Force browser fallback with a block

```ruby
result = client.fetch("https://example.com") do |doc|
  doc.css(".product-price").any?
end
```

### Structured scraping

```ruby
data = client.scrape("https://example.com", {
  title: "h1",
  prices: ".price",
  links: ->(doc) { doc.css("a").map { |a| a["href"] } }
})
```

### Many URLs

```ruby
rows = client.scrape_many(
  ["https://example.com/1", "https://example.com/2"],
  { title: "h1" }
)
```

### Pagination

```ruby
pages = client.paginate(
  "https://example.com/list",
  "a.next",
  limit: 5,
  fields: { title: "h2" }
)
```

### Configuration

```ruby
HybridScraper.configure do |c|
  c.user_agent   = "MyBot/1.0"
  c.timeout      = 20
  c.retries      = 5
  c.rate_limit   = 1.0  # seconds between requests
  c.headless     = true
end
```

## Notes

- Ferrum is an optional dependency. Install it only if you need JavaScript fallback.
- Please respect `robots.txt` and the target site's Terms of Service.
- Prefer official APIs when available.