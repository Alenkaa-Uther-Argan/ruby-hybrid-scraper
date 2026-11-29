module HybridScraper
  module Logger
    LEVELS = { debug: 0, info: 1, warn: 2, error: 3 }.freeze

    SENSITIVE_PATTERNS = [
      /([?&][^=\s]+)=([^&\s]+)/,          # URL query params
      /(password|passwd|pwd|secret|token|api[_-]?key)=\S+/i,
      /(authorization:\s*bearer\s+)\S+/i
    ].freeze

    def self.redact(message)
      text = message.to_s
      SENSITIVE_PATTERNS.each do |pattern|
        text = text.gsub(pattern) do |match|
          if match.include?("=") && !match.downcase.include?("bearer")
            key = match.split("=", 2)[0]
            "#{key}=[REDACTED]"
          elsif match.downcase.include?("bearer")
            match.sub(/\S+\z/, "[REDACTED]")
          else
            "[REDACTED]"
          end
        end
      end
      text
    end

    def self.log(config, level, message)
      threshold = LEVELS.fetch(config.log_level, 1)
      return if LEVELS.fetch(level, 1) < threshold

      prefix = "[HybridScraper][#{level.upcase}]"
      Kernel.warn "#{prefix} #{redact(message)}"
    end

    def self.debug(config, message); log(config, :debug, message); end
    def self.info(config, message);  log(config, :info,  message); end
    def self.warn(config, message);  log(config, :warn,  message); end
    def self.error(config, message); log(config, :error, message); end
  end
end