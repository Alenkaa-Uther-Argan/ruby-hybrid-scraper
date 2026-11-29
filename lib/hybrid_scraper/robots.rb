require "net/http"
require "uri"
require "ipaddr"

module HybridScraper
  module Robots
    def self.allowed?(url, user_agent: "*")
      uri = URI.parse(url)
      robots_uri = uri.dup
      robots_uri.path = "/robots.txt"
      robots_uri.query = nil
      robots_uri.fragment = nil

      http = Net::HTTP.new(robots_uri.host, robots_uri.port)
      http.use_ssl = (robots_uri.scheme == "https")
      http.open_timeout = 10
      http.read_timeout = 10
      response = http.get(robots_uri.request_uri)

      return true unless response.is_a?(Net::HTTPSuccess)

      evaluate(response.body, uri, user_agent)
    rescue StandardError
      true
    end

    def self.evaluate(body, uri, user_agent)
      groups = parse_groups(body)
      group = matching_group(groups, user_agent)
      return true unless group

      path = uri.path.empty? ? "/" : uri.path
      rules = group[:rules].sort_by { |r| -r[:pattern].length }

      # Longest (and most specific) match wins; Allow wins ties.
      best = nil
      rules.each do |rule|
        next unless wildcard_match?(rule[:pattern], path)
        if best.nil? || rule[:pattern].length > best[:pattern].length ||
           (rule[:pattern].length == best[:pattern].length && rule[:type] == :allow)
          best = rule
        end
      end

      return true if best.nil?
      best[:type] == :allow
    end

    def self.parse_groups(body)
      groups = []
      current = nil

      body.each_line do |raw|
        line = raw.strip
        next if line.empty? || line.start_with?("#")

        key, value = line.split(":", 2)
        next unless key && value
        key = key.strip.downcase
        value = value.strip

        case key
        when "user-agent"
          current = { agents: [value], rules: [] }
          groups << current
        when "allow", "disallow"
          next unless current
          current[:rules] << { type: key.to_sym, pattern: value }
        when "crawl-delay"
          # Stored but not enforced here.
          next
        end
      end

      groups
    end

    def self.matching_group(groups, user_agent)
      ua = user_agent.to_s.downcase
      groups.find do |g|
        g[:agents].any? { |a| a == "*" || a.downcase == ua }
      end
    end

    def self.wildcard_match?(pattern, path)
      return true if pattern.nil? || pattern.empty?

      anchored = pattern.end_with?("$")
      p = anchored ? pattern[0...-1] : pattern
      regex_str = Regexp.escape(p).gsub("\\*", ".*")
      regex = anchored ? /\A#{regex_str}\z/ : /\A#{regex_str}/
      regex.match?(path)
    end
  end
end