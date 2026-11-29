module HybridScraper
  class Configuration
    attr_accessor :user_agent, :timeout, :open_timeout, :retries,
                  :retry_delay, :rate_limit, :headless, :browser_options,
                  :proxy, :proxy_username, :proxy_password,
                  :cookies, :headers,
                  :user_agents, :rotate_user_agent,
                  :min_delay, :max_delay,
                  :stealth, :respect_robots,
                  :allow_private_urls,
                  :log_level, :backoff_base, :backoff_max,
                  :max_redirects, :reuse_browser,
                  :middlewares

    def initialize
      @user_agent     = "HybridScraper/#{VERSION} (+https://github.com/yourname/hybrid_scraper)"
      @timeout        = 30
      @open_timeout   = 10
      @retries        = 3
      @retry_delay    = 1
      @rate_limit     = 0.0
      @headless       = true
      @browser_options = {}

      @proxy           = nil
      @proxy_username  = nil
      @proxy_password  = nil
      @cookies         = {}
      @headers         = {}

      @user_agents     = []
      @rotate_user_agent = false
      @min_delay       = 0.0
      @max_delay       = 0.0
      @stealth            = false
      @respect_robots     = false
      @allow_private_urls = false

      @log_level          = :info
      @backoff_base       = 0.5
      @backoff_max        = 8.0
      @max_redirects      = 5
      @reuse_browser      = false
      @middlewares        = []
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