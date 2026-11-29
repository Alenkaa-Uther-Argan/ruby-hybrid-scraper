require "httparty"

module HybridScraper
  module Fetchers
    class StaticFetcher
      def initialize(config)
        @config = config
      end

      def fetch(url)
        response = HTTParty.get(
          url,
          headers: { "User-Agent" => @config.user_agent },
          timeout: @config.timeout
        )

        unless response.success?
          raise HybridScraper::Error, "HTTP #{response.code} for #{url}"
        end

        response.body
      end
    end
  end
end