require "uri"
require "hybrid_scraper/fetchers/static_fetcher"
require "hybrid_scraper/fetchers/browser_fetcher"
require "hybrid_scraper/result"
require "hybrid_scraper/exporter"
require "hybrid_scraper/robots"
require "hybrid_scraper/url_validator"
require "hybrid_scraper/logger"

module HybridScraper
  # High-level scraping client.
  #
  # @example
  #   client = HybridScraper.client
  #   result = client.fetch("https://example.com")
  class Client
    attr_reader :config

    def initialize(config = HybridScraper.configuration)
      @config  = config
      @static  = Fetchers::StaticFetcher.new(config)
      @browser = Fetchers::BrowserFetcher.new(config)
      @last_request_at = nil
      @rate_mutex = Mutex.new
      Logger.warn(@config, "allow_private_urls is enabled; use only in isolated environments") if @config.allow_private_urls
    end

    def fetch(url, selector: nil, cookies: {}, headers: {}, &fallback)
      UrlValidator.validate!(url, allow_private: @config.allow_private_urls)

      context = { url: url, selector: selector, cookies: cookies, headers: headers }
      run_middlewares(:before_request, url, context)

      enforce_rate_limit
      enforce_robots!(url)

      html, mode = fetch_with_retry(url, selector, cookies, headers, &fallback)
      result = Result.new(url, html, mode)

      run_middlewares(:after_response, result, context)
      result
    rescue => e
      run_middlewares(:on_error, e, context)
      raise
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

    def shutdown
      @browser.shutdown if @browser.respond_to?(:shutdown)
    end

    private

    def run_middlewares(hook, *args)
      (@config.middlewares || []).each do |mw|
        next unless mw.respond_to?(hook)
        mw.public_send(hook, *args)
      rescue StandardError => e
        Logger.warn(@config, "Middleware #{mw.class} failed on #{hook}: #{e.class}: #{e.message}")
      end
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
          delay = [@config.backoff_base * (2**(attempts - 1)), @config.backoff_max].min
          delay += rand(0.0..0.25)
          Logger.warn(@config, "Retry #{attempts}/#{@config.retries} for #{url} after #{delay.round(2)}s: #{e.class}")
          sleep delay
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
      unless Robots.allowed?(url, user_agent: @config.user_agent)
        raise HybridScraper::Error, "Blocked by robots.txt: #{url}"
      end

      delay = Robots.crawl_delay(url, user_agent: @config.user_agent)
      sleep(delay) if delay && delay.positive?
    end
  end
end