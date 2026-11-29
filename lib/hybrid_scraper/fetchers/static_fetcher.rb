require "httparty"
require "hybrid_scraper/user_agent"

module HybridScraper
  module Fetchers
    class StaticFetcher
      def initialize(config)
        @config = config
      end

      def fetch(url, cookies: {}, headers: {})
        merged_headers = build_headers(cookies, headers)
        options = {
          headers: merged_headers,
          timeout: @config.timeout
        }

        apply_proxy!(options)

        response = HTTParty.get(url, **options)

        unless response.success?
          raise HybridScraper::Error, "HTTP #{response.code} for #{url}"
        end

        response.body
      end

      private

      def build_headers(cookies, headers)
        h = { "User-Agent" => current_user_agent }
        h.merge!(@config.headers || {})
        h.merge!(headers || {})

        cookie_str = build_cookie_string(cookies)
        h["Cookie"] = cookie_str unless cookie_str.empty?

        h
      end

      def build_cookie_string(cookies)
        merged = (@config.cookies || {}).merge(cookies || {})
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