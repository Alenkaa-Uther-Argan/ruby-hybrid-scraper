require "net/http"
require "uri"
require "ipaddr"
require "resolv"

module HybridScraper
  module Robots
    def self.resolve_ip(host)
      Resolv.getaddress(host)
    rescue StandardError
      nil
    end
    @cache = {}
    @mutex = Mutex.new

    def self.allowed?(url, user_agent: "*")
      group = cached_group(url, user_agent)
      return true unless group

      evaluate_group(group, URI.parse(url))
    end

    def self.crawl_delay(url, user_agent: "*")
      group = cached_group(url, user_agent)
      return nil unless group
      group[:crawl_delay]
    end

    def self.cached_group(url, user_agent)
      uri = URI.parse(url)
      key = "#{uri.scheme}://#{uri.host}:#{uri.port}"

      @mutex.synchronize do
        @cache[key] ||= fetch_and_parse(uri, user_agent)
      end
    end

    def self.fetch_and_parse(uri, user_agent)
      robots_uri = uri.dup
      robots_uri.path = "/robots.txt"
      robots_uri.query = nil
      robots_uri.fragment = nil

      UrlValidator.validate!(robots_uri.to_s, allow_private: false) rescue nil

      ip = resolve_ip(robots_uri.host)
      if ip
        addr = IPAddr.new(ip)
        raise "blocked" if addr.private? || addr.loopback? || addr.link_local?
      end

      http = Net::HTTP.new(ip || robots_uri.host, robots_uri.port)
      http.use_ssl = (robots_uri.scheme == "https")
      http.open_timeout = 10
      http.read_timeout = 10
      http.verify_hostname = robots_uri.host if http.respond_to?(:verify_hostname=)

      response = http.get(robots_uri.request_uri)
      return nil unless response.is_a?(Net::HTTPSuccess)

      groups = parse_groups(response.body)
      matching_group(groups, user_agent)
    rescue StandardError
      nil
    end

    def self.evaluate_group(group, uri)
      path = uri.path.empty? ? "/" : uri.path
      rules = group[:rules].sort_by { |r| -r[:pattern].length }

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
          current = { agents: [value], rules: [], crawl_delay: nil }
          groups << current
        when "allow", "disallow"
          next unless current
          current[:rules] << { type: key.to_sym, pattern: value }
        when "crawl-delay"
          current[:crawl_delay] = value.to_f if current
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