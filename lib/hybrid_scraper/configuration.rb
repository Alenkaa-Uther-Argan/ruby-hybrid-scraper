module HybridScraper
  class Configuration
    attr_accessor :user_agent, :timeout, :open_timeout, :retries,
                  :retry_delay, :rate_limit, :headless, :browser_options

    def initialize
      @user_agent     = "HybridScraper/#{VERSION} (+https://github.com/yourname/hybrid_scraper)"
      @timeout        = 30
      @open_timeout   = 10
      @retries        = 3
      @retry_delay    = 1
      @rate_limit     = 0.0   # seconds between requests
      @headless       = true
      @browser_options = {}
    end
  end

  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield configuration
    end

    def reset_configuration!
      @configuration = Configuration.new
    end
  end
end