require_relative "lib/hybrid_scraper/version"

Gem::Specification.new do |spec|
  spec.name          = "hybrid_scraper"
  spec.version       = HybridScraper::VERSION
  spec.authors       = ["Alenkaa Uther Argan"]
  spec.email         = ["alenkaa@example.com"]
  spec.summary       = "Hybrid web scraper: static HTML first, JavaScript fallback."
  spec.description   = "A Ruby library that fetches pages with fast static HTTP requests and falls back to a headless browser when JavaScript rendering is required."
  spec.homepage      = "https://github.com/Alenkaa-Uther-Argan/ruby-hybrid-scraper"
  spec.license       = "MIT"

  spec.required_ruby_version = ">= 3.1"

  spec.files         = Dir["lib/**/*.rb", "README.md", "LICENSE.txt", "CHANGELOG.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "httparty", ">= 0.21"
  spec.add_dependency "nokogiri", ">= 1.15"
  spec.add_dependency "ferrum", ">= 0.4"

  spec.add_development_dependency "rspec", ">= 3.12"
  spec.add_development_dependency "webmock", ">= 3.18"
  spec.add_development_dependency "vcr", ">= 6.1"
  spec.add_development_dependency "simplecov", ">= 0.22"
  spec.add_development_dependency "yard", ">= 0.9"
  spec.add_development_dependency "rubocop", ">= 1.50"

  spec.metadata = {
    "homepage_uri" => spec.homepage,
    "source_code_uri" => spec.homepage,
    "changelog_uri" => "#{spec.homepage}/blob/main/CHANGELOG.md"
  }
end