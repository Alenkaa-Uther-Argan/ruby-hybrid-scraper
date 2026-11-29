require "uri"
require "ipaddr"
require "resolv"

module HybridScraper
  module UrlValidator
    BLOCKED_HOSTS = %w[localhost].freeze
    METADATA_IP = "169.254.169.254".freeze

    def self.validate!(url, allow_private: false)
      uri = URI.parse(url.to_s)
      raise HybridScraper::Error, "Invalid URL: #{url}" unless uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)
      raise HybridScraper::Error, "URL must use http or https" unless %w[http https].include?(uri.scheme)
      raise HybridScraper::Error, "URL host is missing" if uri.host.nil? || uri.host.empty?

      host = uri.host.downcase
      return if allow_private

      raise HybridScraper::Error, "Blocked host: #{host}" if BLOCKED_HOSTS.include?(host) || host.end_with?(".local")

      ip = resolve_ip(host)
      if ip
        addr = IPAddr.new(ip)
        raise HybridScraper::Error, "Blocked private or metadata address" if private_or_metadata?(addr)
      end

      true
    rescue URI::InvalidURIError => e
      raise HybridScraper::Error, "Invalid URL: #{e.message}"
    end

    def self.resolve_ip(host)
      Resolv.getaddress(host)
    rescue StandardError
      nil
    end

    def self.private_or_metadata?(addr)
      return true if addr.to_s == METADATA_IP
      addr.private? || addr.loopback? || addr.link_local?
    rescue StandardError
      false
    end
  end
end