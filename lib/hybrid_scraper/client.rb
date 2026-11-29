require "uri"
require "hybrid_scraper/fetchers/static_fetcher"
require "hybrid_scraper/fetchers/browser_fetcher"
require "hybrid_scraper/result"

module HybridScraper
  class Client
    attr_reader :config

    def initialize(config = HybridScraper.configuration)
      @config  = config
      @static  = Fetchers::StaticFetcher.new(config)
      @browser = Fetchers::BrowserFetcher.new(config)
      @last_request_at = nil
    end

    # url: String
    # options:
    #   selector: CSS selector used to decide if static result is enough
    #   fallback: Proc/lambda receiving Nokogiri::HTML::Document, returns truthy if browser needed
    def fetch(url, selector: nil, &fallback)
      enforce_rate_limit
      html, mode = fetch_with_retry(url, selector, &fallback)
      Result.new(url, html, mode)
    end

    def scrape(url, fields = {}, selector: nil, &fallback)
      fetch(url, selector: selector, &fallback).extract(fields)
    end

    def scrape_many(urls, fields = {}, selector: nil, &fallback)
      urls.map { |u| scrape(u, fields, selector: selector, &fallback).merge("_url" => u) }
    end

    def paginate(start_url, next_selector, limit: 10, fields: {}, selector: nil, &fallback)
      results = []
      current = start_url
      visited = []

      limit.times do
        break if current.nil? || visited.include?(current)
        visited << current

        result = fetch(current, selector: selector, &fallback)
        results << (fields.empty? ? result : result.extract(fields).merge("_url" => current))

        href = result.css(next_selector).first&.[]("href")
        current = href ? URI.join(current, href).to_s : nil
      end

      results
    end

    private

    def fetch_with_retry(url, selector, &fallback)
      attempts = 0
      begin
        attempts += 1
        static_html = @static.fetch(url)
        doc = Nokogiri::HTML(static_html)

        needs_browser =
          if block_given?
            !fallback.call(doc)
          elsif selector
            doc.css(selector).empty?
          else
            false
          end

        if needs_browser
          browser_html = @browser.fetch(url)
          [browser_html, :browser]
        else
          [static_html, :static]
        end
      rescue => e
        if attempts < @config.retries
          sleep @config.retry_delay
          retry
        end
        raise HybridScraper::Error, "Failed to fetch #{url}: #{e.class}: #{e.message}"
      end
    end

    def enforce_rate_limit
      return if @config.rate_limit.to_f <= 0
      if @last_request_at
        elapsed = Time.now - @last_request_at
        sleep(@config.rate_limit - elapsed) if elapsed < @config.rate_limit
      end
      @last_request_at = Time.now
    end
  end
end