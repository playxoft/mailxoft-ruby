# frozen_string_literal: true

module Mailxoft
  module Resources
    # Small helpers shared by the resources.
    class Base
      def initialize(http)
        @http = http
      end

      def inspect
        "#<#{self.class.name}>"
      end

      private

      # A hash argument and keyword arguments as one hash with string keys.
      def merge(params, fields)
        merged = {}
        (params || {}).each { |name, value| merged[name.to_s] = value }
        fields.each { |name, value| merged[name.to_s] = value }
        merged
      end

      # "/<resource>/<id><action>", with the ID URL encoded (emails can be IDs too).
      def item_path(resource, id, action = "")
        # Otherwise get("") would call the list route instead.
        raise ArgumentError, "Mailxoft: the ID is empty. Pass the ID of the item." if id.to_s.strip.empty?

        "/#{resource}/#{escape(id)}#{action}"
      end

      def escape(id)
        URI.encode_www_form_component(id.to_s).gsub("+", "%20")
      end

      # Every item of a list, fetching pages as you go, starting at params["cursor"].
      # Returns an Enumerator, or walks it when a block is given.
      def paginate(params, block, &fetch_page)
        items = Enumerator.new do |yielder|
          cursor = params["cursor"]
          loop do
            page = fetch_page.call(params.merge("cursor" => cursor))
            page.fetch("data").each { |item| yielder << item }
            cursor = page["next_cursor"]
            break if cursor.nil? || cursor.to_s.empty?
          end
        end
        block ? items.each(&block) : items
      end

      # A DELETE. When an earlier try got no answer it may have deleted the item already,
      # so not_found then counts as done.
      def delete_item(path, id)
        after_lost_answer = ->(error) { error.code == "not_found" ? { "id" => id, "deleted" => true } : nil }
        @http.request("DELETE", path, after_lost_answer: after_lost_answer)
      end

      def new_idempotency_key
        HttpClient.new_idempotency_key
      end
    end
  end
end
