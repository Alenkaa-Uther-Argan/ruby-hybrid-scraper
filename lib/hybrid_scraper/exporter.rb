require "csv"
require "json"

module HybridScraper
  module Exporter
    def self.to_csv(rows, path, headers: nil)
      rows = Array(rows)
      headers ||= rows.first.is_a?(Hash) ? rows.first.keys : []

      CSV.open(path, "w") do |csv|
        csv << headers
        rows.each do |row|
          csv << headers.map do |h|
            key = h.to_s
            if row.is_a?(Hash)
              row.key?(h) ? row[h] : row[key.to_sym]
            elsif row.respond_to?(h)
              row.public_send(h)
            else
              nil
            end
          rescue NoMethodError, TypeError
            nil
          end
        end
      end
      path
    end

    def self.to_json(rows, path, pretty: true)
      rows = Array(rows)
      data = rows.map do |r|
        if r.is_a?(Hash)
          r
        elsif r.respond_to?(:to_h)
          r.to_h
        else
          r
        end
      rescue NoMethodError, TypeError
        r
      end
      json = pretty ? JSON.pretty_generate(data) : data.to_json
      File.write(path, json)
      path
    end
  end
end