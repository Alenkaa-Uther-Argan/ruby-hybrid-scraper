require_relative "lib/hybrid_scraper/version"

Gem::Specification.new do |spec|
  spec.name          = "hybrid_scraper"
  spec.version       = HybridScraper::VERSION
  spec.authors       = ["Your Name"]
  spec.email         = ["you@example.com"]
  spec.summary       = "Hybrid web scraper: static HTML first, JavaScript fallback."
  spec.description   = "A Ruby library that fetches pages with fast static HTTP requests and falls back to a headless browser when JavaScript rendering is required."
  spec.homepage      = "https://github.com/yourname/hybrid_scraper"
  spec.license       = "MIT"

  spec.files         = Dir["lib/**/*.rb", "README.md", "LICENSE.txt"]
  spec.require_paths = ["lib"]

  spec.add_dependency "httparty", ">= 0.21"
  spec.add_dependency "nokogiri", ">= 1.15"

  # Ferrum is optional; required only when JavaScript fallback is used.
  spec.add_development_dependency "ferrum", ">= 0.4"
  spec.add_development_dependency "rspec", ">= 3.12"
end