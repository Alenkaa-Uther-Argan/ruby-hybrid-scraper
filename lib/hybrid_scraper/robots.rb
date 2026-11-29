require "net/http"
require "uri"

module HybridScraper
  module Robots
    def self.allowed?(url, user_agent: "*")
      uri = URI.parse(url)
      robots_uri = uri.dup
      robots_uri.path = "/robots.txt"
      robots_uri.query = nil
      robots_uri.fragment = nil

      response = Net::HTTP.get_response(robots_uri)
      return true unless response.is_a?(Net::HTTPSuccess)

      body = response.body
      allowed = true
      applicable = false

      body.each_line do |line|
        line.strip!
        next if line.empty? || line.start_with?("#")

        if line.downcase.start_with?("user-agent:")
          ua = line.split(":", 2)[1].strip
          applicable = (ua == "*" || ua.downcase == user_agent.to_s.downcase)
          next
        end

        next unless applicable
        if line.downcase.start_with?("disallow:")
          path = line.split(":", 2)[1].strip
          next if path.empty?
          if uri.path.start_with?(path)
            allowed = false
            break
          end
        elsif line.downcase.start_with?("allow:")
          path = line.split(":", 2)[1].strip
          if uri.path.start_with?(path)
            allowed = true
          end
        end
      end

      allowed
    rescue StandardError
      true
    end
  end
end