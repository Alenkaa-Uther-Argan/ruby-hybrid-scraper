module HybridScraper
  module Fetchers
    class BrowserFetcher
      def initialize(config)
        @config = config
      end

      def fetch(url)
        require "ferrum"
        browser = Ferrum::Browser.new(
          headless: @config.headless,
          **@config.browser_options
        )
        browser.goto(url)
        browser.body
      rescue LoadError
        raise HybridScraper::Error,
              "Ferrum is not installed. Install it with: gem install ferrum"
      ensure
        browser&.quit
      end
    end
  end
end