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
          csv << headers.map { |h| row.is_a?(Hash) ? row[h] : row.public_send(h) rescue nil }
        end
      end
      path
    end

    def self.to_json(rows, path, pretty: true)
      rows = Array(rows)
      data = rows.map { |r| r.is_a?(Hash) ? r : r.respond_to?(:extract) ? r.extract({}) : r.to_h rescue r }
      json = pretty ? JSON.pretty_generate(data) : data.to_json
      File.write(path, json)
      path
    end
  end
end