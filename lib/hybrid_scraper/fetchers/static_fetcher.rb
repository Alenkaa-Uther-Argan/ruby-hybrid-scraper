require "httparty"
require "uri"
require "hybrid_scraper/user_agent"

module HybridScraper
  module Fetchers
    class StaticFetcher
      def initialize(config)
        @config = config
        @cookie_jar = {}
        @jar_mutex = Mutex.new
      end

      def fetch(url, cookies: {}, headers: {})
        merged_headers = build_headers(url, cookies, headers)
        options = {
          headers: merged_headers,
          timeout: @config.timeout,
          open_timeout: @config.open_timeout
        }

        apply_proxy!(options)

        response = HTTParty.get(url, **options)

        unless response.success?
          raise HybridScraper::Error, "HTTP #{response.code} for #{url}"
        end

        store_cookies(response, url)
        response.body
      end

      private

      def build_headers(url, cookies, headers)
        h = { "User-Agent" => current_user_agent }
        h.merge!(@config.headers || {})
        h.merge!(headers || {})

        cookie_str = build_cookie_string(url, cookies)
        h["Cookie"] = cookie_str unless cookie_str.empty?

        h
      end

      def build_cookie_string(url, cookies)
        uri = URI.parse(url)
        host = uri.host

        merged = {}

        # Domain-scoped global cookies.
        global = @config.cookies || {}
        if global.values.all? { |v| v.is_a?(Hash) }
          global.each do |domain, cks|
            if domain.to_s == "*" || domain.to_s == host || host&.end_with?(domain.to_s)
              merged.merge!(cks || {})
            end
          end
        else
          merged.merge!(global)
        end

        # Cookie jar (response-based), scoped by domain.
        @jar_mutex.synchronize do
          @cookie_jar.each do |domain, cks|
            if domain == host || host&.end_with?(domain.to_s.sub(/\A\./, ""))
              merged.merge!(cks || {})
            end
          end
        end

        merged.merge!(cookies || {})
        merged.map { |k, v| "#{k}=#{v}" }.join("; ")
      end

      def current_user_agent
        if @config.rotate_user_agent
          UserAgent.pick(@config)
        else
          @config.user_agent
        end
      end

      def store_cookies(response, url)
        host = URI.parse(url).host
        raw = response.headers["set-cookie"] rescue nil
        return if raw.nil?

        Array(raw).each do |header|
          header.to_s.split("\n").each do |line|
            parse_and_store_cookie(line, host)
          end
        end
      rescue StandardError
        # Cookie parsing should never break scraping.
      end

      def parse_and_store_cookie(line, default_host)
        return if line.nil? || line.strip.empty?
        parts = line.split(";").map(&:strip)
        name_value = parts.first
        return unless name_value && name_value.include?("=")

        name, value = name_value.split("=", 2)
        return if name.nil? || name.strip.empty?

        domain = default_host
        parts[1..].each do |attr|
          if attr.downcase.start_with?("domain=")
            domain = attr.split("=", 2)[1].to_s.strip.sub(/\A\./, "")
          end
        end

        @jar_mutex.synchronize do
          @cookie_jar[domain] ||= {}
          @cookie_jar[domain][name.strip] = value.to_s.strip
        end
      end

      def apply_proxy!(options)
        return unless @config.proxy

        uri = URI.parse(@config.proxy)
        options[:http_proxyaddr] = uri.host
        options[:http_proxyport] = uri.port
        if @config.proxy_username
          options[:http_proxyuser] = @config.proxy_username
          options[:http_proxypass] = @config.proxy_password
        end
      end
    end
  end
end