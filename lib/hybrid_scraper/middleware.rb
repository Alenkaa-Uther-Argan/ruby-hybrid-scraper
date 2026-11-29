module HybridScraper
  module Middleware
    # Base class for middleware. Override hooks as needed.
    class Base
      def before_request(url, context); end
      def after_response(result, context); end
      def on_error(error, context); end
    end
  end
end