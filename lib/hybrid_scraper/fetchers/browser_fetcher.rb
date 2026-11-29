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

      # Simple form-based login helper.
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
        browser.type(username)
        pass_el.focus
        browser.type(password)
        submit_el&.click

        sleep 1
        { url: browser.current_url, html: browser.body }
      ensure
        browser&.quit
      end

      private

      def new_browser
        opts = {
          headless: @config.headless
        }

        opts[:browser_options] = build_browser_options

        Ferrum::Browser.new(**opts)
      end

      def build_browser_options
        bo = (@config.browser_options || {}).dup

        if @config.proxy
          uri = URI.parse(@config.proxy)
          proxy_str = "#{uri.host}:#{uri.port}"
          bo["proxy-server"] = proxy_str
        end

        if @config.stealth
          bo["disable-blink-features"] = "AutomationControlled"
        end

        bo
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
        merged = (@config.cookies || {}).merge(cookies || {})
        return if merged.empty?

        uri = URI.parse(url)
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