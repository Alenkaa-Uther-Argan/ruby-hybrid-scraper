require "uri"
require "hybrid_scraper/user_agent"

module HybridScraper
  module Fetchers
    class BrowserFetcher
      def initialize(config)
        @config = config
      end

      def fetch(url, cookies: {}, headers: {})
        browser = nil
        require "ferrum"
        browser = new_browser
        apply_stealth(browser)
        apply_headers(browser, headers)
        apply_cookies(browser, url, cookies)

        browser.goto(url)
        browser.body
      rescue LoadError
        raise HybridScraper::Error,
              "Ferrum is not installed. Install it with: gem install ferrum"
      ensure
        browser&.quit
      end

      def login(url, username:, password:,
                username_selector: "input[name='username'], input[name='email'], input[type='email']",
                password_selector: "input[type='password']",
                submit_selector: "button[type='submit'], input[type='submit']")
        browser = nil
        require "ferrum"
        browser = new_browser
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
      ensure
        browser&.quit
      end

      private

      def new_browser
        proxy_hash = nil
        if @config.proxy
          uri = URI.parse(@config.proxy)
          proxy_hash = { host: uri.host, port: uri.port }
          proxy_hash[:user] = @config.proxy_username if @config.proxy_username
          proxy_hash[:password] = @config.proxy_password if @config.proxy_password
        end

        bo = (@config.browser_options || {}).dup
        if @config.stealth
          bo["disable-blink-features"] = "AutomationControlled"
        end

        Ferrum::Browser.new(
          headless: @config.headless,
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