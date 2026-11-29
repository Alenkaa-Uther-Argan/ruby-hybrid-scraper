require "hybrid_scraper/version"
require "hybrid_scraper/configuration"
require "hybrid_scraper/logger"
require "hybrid_scraper/middleware"
require "hybrid_scraper/user_agent"
require "hybrid_scraper/result"
require "hybrid_scraper/client"
require "hybrid_scraper/exporter"
require "hybrid_scraper/robots"
require "hybrid_scraper/url_validator"

module HybridScraper
  class Error < StandardError; end
  class NetworkError < Error; end
  class HTTPError < Error; end
  class TimeoutError < Error; end
  class BrowserError < Error; end

  autoload :StaticFetcher, "hybrid_scraper/fetchers/static_fetcher"
  autoload :BrowserFetcher, "hybrid_scraper/fetchers/browser_fetcher"

  def self.client(config = configuration)
    Client.new(config)
  end
end