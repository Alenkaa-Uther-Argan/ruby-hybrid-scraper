require "nokogiri"

module HybridScraper
  class Result
    attr_reader :url, :html, :mode

    def initialize(url, html, mode)
      @url  = url
      @html = html
      @mode = mode
      @doc  = Nokogiri::HTML(html)
    end

    def doc
      @doc
    end

    def css(selector)
      @doc.css(selector)
    end

    def xpath(selector)
      @doc.xpath(selector)
    end

    def text(selector)
      @doc.css(selector).map { |n| n.text.strip }.reject(&:empty?)
    end

    # fields: { name => css_selector_or_proc }
    def extract(fields = {})
      fields.each_with_object({}) do |(name, selector), out|
        if selector.is_a?(Proc)
          out[name] = selector.call(@doc)
        else
          nodes = @doc.css(selector.to_s)
          out[name] = nodes.size > 1 ? nodes.map { |n| n.text.strip } : nodes.first&.text&.strip
        end
      end
    end

    def to_h
      { url: @url, mode: @mode }
    end

    def to_json(*args)
      require "json"
      to_h.merge(html: @html).to_json(*args)
    end
  end
end