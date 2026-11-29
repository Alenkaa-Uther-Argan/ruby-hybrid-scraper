require "httparty"
require "uri"
require "hybrid_scraper/user_agent"

module HybridScraper
  module Fetchers
    class StaticFetcher
      def initialize(config)
        @config = config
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
          # Backward-compatible flat cookies: apply to all hosts.
          merged.merge!(global)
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