require "uri"
require "hybrid_scraper/user_agent"
require "hybrid_scraper/url_validator"
require "hybrid_scraper/logger"

module HybridScraper
  module Fetchers
    class BrowserFetcher
      def initialize(config)
        @config = config
        @browser_mutex = Mutex.new
        @browser_instance = nil
      end

      def fetch(url, cookies: {}, headers: {})
        UrlValidator.validate!(url, allow_private: @config.allow_private_urls)

        browser = acquire_browser
        apply_stealth(browser)
        apply_headers(browser, headers)
        apply_cookies(browser, url, cookies)

        browser.goto(url)
        html = browser.body

        release_browser(browser) unless @config.reuse_browser
        html
      rescue LoadError
        raise HybridScraper::Error,
              "Ferrum is not installed. Install it with: gem install ferrum"
      rescue Ferrum::TimeoutError, Timeout::Error => e
        handle_browser_failure(browser, e)
        raise HybridScraper::TimeoutError, "Browser timeout for #{url}: #{e.message}"
      rescue StandardError => e
        handle_browser_failure(browser, e)
        raise HybridScraper::BrowserError, "Browser error for #{url}: #{e.message}"
      end

      def login(url, username:, password:,
                username_selector: "input[name='username'], input[name='email'], input[type='email']",
                password_selector: "input[type='password']",
                submit_selector: "button[type='submit'], input[type='submit']")
        UrlValidator.validate!(url, allow_private: @config.allow_private_urls)

        browser = acquire_browser
        browser.goto(url)

        user_el = browser.at_css(username_selector)
        pass_el = browser.at_css(password_selector)
        submit_el = browser.at_css(submit_selector)

        raise HybridScraper::Error, "Login form not found" unless user_el && pass_el

        user_el.focus
        user_el.type(username)
        pass_el.focus
        pass_el.type(password)
        submit_el&.click

        sleep 1
        { url: browser.current_url, html: browser.body }
      rescue StandardError => e
        handle_browser_failure(browser, e)
        raise HybridScraper::BrowserError, "Browser login failed: #{e.message}"
      ensure
        release_browser(browser) unless @config.reuse_browser
      end

      def shutdown
        @browser_mutex.synchronize do
          @browser_instance&.quit
          @browser_instance = nil
        end
      end

      private

      def handle_browser_failure(browser, _error)
        if @config.reuse_browser
          # Drop the potentially broken instance so the next call recreates it.
          @browser_mutex.synchronize do
            browser&.quit
            @browser_instance = nil if browser == @browser_instance
          end
        else
          browser&.quit
        end
      end

      def acquire_browser
        if @config.reuse_browser
          @browser_mutex.synchronize do
            @browser_instance ||= new_browser
          end
        else
          new_browser
        end
      end

      def release_browser(browser)
        browser&.quit unless @config.reuse_browser
      end

      def new_browser
        proxy_hash = nil
        if @config.proxy
          uri = URI.parse(@config.proxy)
          proxy_hash = { host: uri.host, port: uri.port }
          proxy_hash[:user] = @config.proxy_username if @config.proxy_username
          proxy_hash[:password] = @config.proxy_password if @config.proxy_password
        end

        bo = (@config.browser_options || {}).dup
        bo["disable-extensions"] = nil unless bo.key?("disable-extensions")
        bo["disable-file-system"] = nil unless bo.key?("disable-file-system")
        bo["disable-dev-shm-usage"] = nil unless bo.key?("disable-dev-shm-usage")

        if @config.stealth
          bo["disable-blink-features"] = "AutomationControlled"
        end

        Ferrum::Browser.new(
          headless: @config.headless,
          timeout: @config.timeout,
          proxy: proxy_hash,
          browser_options: bo
        )
      end

      def apply_stealth(browser)
        return unless @config.stealth
        browser.headers.set("User-Agent" => current_user_agent)
      end

      def apply_headers(browser, headers)
        merged = (@config.headers || {}).merge(headers || {})
        merged["User-Agent"] = current_user_agent unless merged.key?("User-Agent")
        browser.headers.set(merged) unless merged.empty?
      end

      def apply_cookies(browser, url, cookies)
        uri = URI.parse(url)
        merged = {}

        global = @config.cookies || {}
        if global.values.all? { |v| v.is_a?(Hash) }
          (global[uri.host] || global["*"] || {}).each { |k, v| merged[k] = v }
        else
          merged.merge!(global)
        end
        merged.merge!(cookies || {})

        return if merged.empty?

        merged.each do |name, value|
          browser.cookies.set(name: name.to_s, value: value.to_s, domain: uri.host)
        end
      end

      def current_user_agent
        if @config.rotate_user_agent
          UserAgent.pick(@config)
        else
          @config.user_agent
        end
      end
    end
  end
end