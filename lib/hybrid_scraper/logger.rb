module HybridScraper
  module Logger
    LEVELS = { debug: 0, info: 1, warn: 2, error: 3 }.freeze

    def self.log(config, level, message)
      threshold = LEVELS.fetch(config.log_level, 1)
      return if LEVELS.fetch(level, 1) < threshold

      prefix = "[HybridScraper][#{level.upcase}]"
      warn "#{prefix} #{message}"
    end

    def self.debug(config, message); log(config, :debug, message); end
    def self.info(config, message);  log(config, :info,  message); end
    def self.warn(config, message);  log(config, :warn,  message); end
    def self.error(config, message); log(config, :error, message); end
  end
end