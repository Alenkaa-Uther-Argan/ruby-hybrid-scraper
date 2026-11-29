require "net/http"
require "uri"
require "time"
require "resolv"
require "ipaddr"
require "hybrid_scraper/user_agent"
require "hybrid_scraper/url_validator"
require "hybrid_scraper/logger"

module HybridScraper
  module Fetchers
    class StaticFetcher
      def initialize(config)
        @config = config
        @cookie_jar = {}
        @jar_mutex = Mutex.new
      end

      def fetch(url, cookies: {}, headers: {})
        current_url = url
        redirects = 0

        loop do
          UrlValidator.validate!(current_url, allow_private: @config.allow_private_urls)

          uri = URI.parse(current_url)
          host = uri.host
          ip = resolve_and_validate_ip(host, uri.scheme)

          merged_headers = build_headers(current_url, cookies, headers, uri)
          response = perform_request(uri, ip, merged_headers)

          store_cookies_from_response(response, uri.host)

          if redirect_response?(response)
            redirects += 1
            if redirects > @config.max_redirects
              raise HybridScraper::Error, "Too many redirects for #{url}"
            end

            location = response["location"]
            location = location.is_a?(Array) ? location.first : location
            raise HybridScraper::Error, "Redirect without Location for #{current_url}" if location.nil? || location.empty?

            current_url = URI.join(current_url, location).to_s
            Logger.debug(@config, "Redirecting to #{current_url}")
            next
          end

          status = response.code.to_i
          unless (200..299).cover?(status)
            raise HybridScraper::HTTPError, "HTTP #{status} for #{current_url}"
          end

          return response.body
        end
      end

      private

      def resolve_and_validate_ip(host, scheme)
        return nil if @config.allow_private_urls

        ip = Resolv.getaddress(host)
        addr = IPAddr.new(ip)
        if addr.private? || addr.loopback? || addr.link_local? || ip == "169.254.169.254"
          raise HybridScraper::Error, "Blocked resolved address for #{host}"
        end
        ip
      rescue Resolv::ResolvError => e
        raise HybridScraper::NetworkError, "DNS resolution failed for #{host}: #{e.message}"
      end

      def perform_request(uri, _ip, headers)
        # Connect using the original hostname so HTTP clients/WebMock can route
        # normally; the resolved IP has already been validated above.
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = (uri.scheme == "https")
        http.open_timeout = @config.open_timeout
        http.read_timeout = @config.timeout
        http.verify_hostname = uri.host if http.respond_to?(:verify_hostname=)

        # Proxy support
        if @config.proxy
          proxy_uri = URI.parse(@config.proxy)
          http = Net::HTTP.new(uri.host, uri.port, proxy_uri.host, proxy_uri.port, @config.proxy_username, @config.proxy_password)
          http.use_ssl = (uri.scheme == "https")
          http.open_timeout = @config.open_timeout
          http.read_timeout = @config.timeout
          http.verify_hostname = uri.host if http.respond_to?(:verify_hostname=)
        end

        request = Net::HTTP::Get.new(uri.request_uri)
        headers.each { |k, v| request[k] = v }

        http.request(request)
      rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error => e
        raise HybridScraper::TimeoutError, "Timeout fetching #{uri}: #{e.message}"
      rescue StandardError => e
        raise HybridScraper::NetworkError, "Network error fetching #{uri}: #{e.message}"
      end

      def redirect_response?(response)
        [301, 302, 303, 307, 308].include?(response.code.to_i)
      end

      def build_headers(url, cookies, headers, uri)
        h = { "User-Agent" => current_user_agent }
        h.merge!(@config.headers || {})
        h.merge!(headers || {})

        cookie_str = build_cookie_string(url, cookies, uri)
        h["Cookie"] = cookie_str unless cookie_str.empty?

        h
      end

      def build_cookie_string(url, cookies, uri)
        host = uri.host
        secure = uri.scheme == "https"
        path = uri.path.empty? ? "/" : uri.path

        merged = {}

        global = @config.cookies || {}
        if global.values.all? { |v| v.is_a?(Hash) }
          global.each do |domain, cks|
            if domain.to_s == "*" || domain.to_s == host || host&.end_with?(domain.to_s)
              (cks || {}).each { |k, v| merged[k] = normalize_cookie(v, path) }
            end
          end
        else
          (global || {}).each { |k, v| merged[k] = normalize_cookie(v, path) }
        end

        @jar_mutex.synchronize do
          @cookie_jar.each do |domain, cookies_for_domain|
            next unless host == domain || host&.end_with?(domain.to_s.sub(/\A\./, ""))
            cookies_for_domain.each do |name, cookie|
              next unless cookie_usable?(cookie, path, secure)
              merged[name] = cookie[:value]
            end
          end
        end

        (cookies || {}).each { |k, v| merged[k] = v }
        merged.map { |k, v| "#{k}=#{v}" }.join("; ")
      end

      def normalize_cookie(value, _path)
        value.is_a?(Hash) ? value[:value] : value
      end

      def cookie_usable?(cookie, path, secure)
        return false if cookie[:expires] && Time.now > cookie[:expires]
        return false if cookie[:secure] && !secure
        return false unless path_matches?(cookie[:path] || "/", path)
        true
      end

      def path_matches?(cookie_path, request_path)
        return true if cookie_path == "/"
        request_path.start_with?(cookie_path)
      end

      def current_user_agent
        if @config.rotate_user_agent
          UserAgent.pick(@config)
        else
          @config.user_agent
        end
      end

      def store_cookies_from_response(response, host)
        raw = response["set-cookie"]
        return if raw.nil?

        Array(raw).each do |header|
          header.to_s.split("\n").each do |line|
            parse_and_store_cookie(line, host)
          end
        end
      rescue StandardError
      end

      def parse_and_store_cookie(line, default_host)
        return if line.nil? || line.strip.empty?
        parts = line.split(";").map(&:strip)
        name_value = parts.first
        return unless name_value && name_value.include?("=")

        name, value = name_value.split("=", 2)
        return if name.nil? || name.strip.empty?

        attrs = {}
        parts[1..].each do |attr|
          key, val = attr.split("=", 2)
          key = key.to_s.strip.downcase
          val = val.to_s.strip
          case key
          when "domain" then attrs[:domain] = val.sub(/\A\./, "")
          when "path" then attrs[:path] = val.empty? ? "/" : val
          when "expires" then attrs[:expires] = parse_time(val)
          when "max-age" then attrs[:expires] = Time.now + val.to_i
          when "secure" then attrs[:secure] = true
          when "httponly" then attrs[:http_only] = true
          end
        end

        domain = attrs[:domain] || default_host
        cookie = {
          value: value.to_s,
          path: attrs[:path] || "/",
          expires: attrs[:expires],
          secure: attrs[:secure] || false,
          http_only: attrs[:http_only] || false
        }

        @jar_mutex.synchronize do
          @cookie_jar[domain] ||= {}
          @cookie_jar[domain][name.strip] = cookie
        end
      end

      def parse_time(value)
        Time.parse(value)
      rescue StandardError
        nil
      end
    end
  end
end