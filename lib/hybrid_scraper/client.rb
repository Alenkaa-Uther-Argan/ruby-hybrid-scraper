require "uri"
require "hybrid_scraper/fetchers/static_fetcher"
require "hybrid_scraper/fetchers/browser_fetcher"
require "hybrid_scraper/result"
require "hybrid_scraper/exporter"
require "hybrid_scraper/robots"
require "hybrid_scraper/url_validator"

module HybridScraper
  class Client
    attr_reader :config

    def initialize(config = HybridScraper.configuration)
      @config  = config
      @static  = Fetchers::StaticFetcher.new(config)
      @browser = Fetchers::BrowserFetcher.new(config)
      @last_request_at = nil
      @rate_mutex = Mutex.new
    end

    def fetch(url, selector: nil, cookies: {}, headers: {}, &fallback)
      UrlValidator.validate!(url, allow_private: @config.allow_private_urls)
      enforce_rate_limit
      enforce_robots!(url)

      html, mode = fetch_with_retry(url, selector, cookies, headers, &fallback)
      Result.new(url, html, mode)
    end

    def scrape(url, fields = {}, selector: nil, cookies: {}, headers: {}, &fallback)
      fetch(url, selector: selector, cookies: cookies, headers: headers, &fallback).extract(fields)
    end

    def scrape_many(urls, fields = {}, selector: nil, cookies: {}, headers: {}, &fallback)
      urls.map do |u|
        scrape(u, fields, selector: selector, cookies: cookies, headers: headers, &fallback).merge("_url" => u)
      end
    end

    def paginate(start_url, next_selector, limit: 10, fields: {}, selector: nil, cookies: {}, headers: {}, &fallback)
      results = []
      current = start_url
      visited = []

      limit.times do
        break if current.nil? || visited.include?(current)
        visited << current

        result = fetch(current, selector: selector, cookies: cookies, headers: headers, &fallback)
        results << (fields.empty? ? result : result.extract(fields).merge("_url" => current))

        href = result.css(next_selector).first&.[]("href")
        current = href ? URI.join(current, href).to_s : nil
      end

      results
    end

    def login(url, username:, password:, **opts)
      @browser.login(url, username: username, password: password, **opts)
    end

    def export_csv(rows, path, headers: nil)
      Exporter.to_csv(rows, path, headers: headers)
    end

    def export_json(rows, path, pretty: true)
      Exporter.to_json(rows, path, pretty: pretty)
    end

    private

    def fetch_with_retry(url, selector, cookies, headers, &fallback)
      attempts = 0
      begin
        attempts += 1
        static_html = @static.fetch(url, cookies: cookies, headers: headers)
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
          browser_html = @browser.fetch(url, cookies: cookies, headers: headers)
          [browser_html, :browser]
        else
          [static_html, :static]
        end
      rescue LoadError
        raise
      rescue => e
        if attempts <= @config.retries
          sleep @config.retry_delay
          retry
        end
        raise HybridScraper::Error, "Failed to fetch #{url}: #{e.class}: #{e.message}"
      end
    end

    def enforce_rate_limit
      @rate_mutex.synchronize do
        delay = base_delay + jitter
        if @last_request_at
          elapsed = Time.now - @last_request_at
          sleep(delay - elapsed) if elapsed < delay
        end
        @last_request_at = Time.now
      end
    end

    def base_delay
      @config.rate_limit.to_f
    end

    def jitter
      min = @config.min_delay.to_f
      max = @config.max_delay.to_f
      return 0.0 if max <= min
      rand(min..max)
    end

    def enforce_robots!(url)
      return unless @config.respect_robots
      unless Robots.allowed?(url)
        raise HybridScraper::Error, "Blocked by robots.txt: #{url}"
      end

      delay = Robots.crawl_delay(url)
      sleep(delay) if delay && delay.positive?
    end
  end
end