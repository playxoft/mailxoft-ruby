# frozen_string_literal: true

module Mailxoft
  module Resources
    # /v1/webhooks: the endpoints that get events (needs a full access key), and verify for
    # the events they get.
    class Webhooks < Base
      def list(params = {}, **fields)
        @http.request("GET", "/webhooks", query: merge(params, fields))
      end

      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # Fields: url, events, and optionally description. Answers with the signing secret,
      # shown only this once.
      def create(params = {}, **fields)
        @http.request("POST", "/webhooks", body: merge(params, fields))
      end

      def get(endpoint_id)
        @http.request("GET", item_path("webhooks", endpoint_id))
      end

      # Fields: url, events, enabled, description.
      def update(endpoint_id, params = {}, **fields)
        @http.request("PATCH", item_path("webhooks", endpoint_id), body: merge(params, fields))
      end

      def delete(endpoint_id)
        delete_item(item_path("webhooks", endpoint_id), endpoint_id)
      end

      # The old secret stops working at once.
      def rotate_secret(endpoint_id)
        @http.request("POST", item_path("webhooks", endpoint_id, "/rotate-secret"))
      end

      # Sends one test event now and reports how it went.
      def test(endpoint_id)
        @http.request("POST", item_path("webhooks", endpoint_id, "/test"))
      end

      # One page of the endpoint's deliveries, newest first. Filters: limit, cursor, status.
      def deliveries(endpoint_id, params = {}, **fields)
        @http.request("GET", item_path("webhooks", endpoint_id, "/deliveries"), query: merge(params, fields))
      end

      # With the payload and the start of the endpoint's answer.
      def delivery(endpoint_id, delivery_id)
        @http.request("GET", item_path("webhooks", endpoint_id, item_path("deliveries", delivery_id)))
      end

      # Queues the same payload again (same event ID).
      def retry_delivery(endpoint_id, delivery_id)
        @http.request("POST", item_path("webhooks", endpoint_id, item_path("deliveries", delivery_id, "/retry")))
      end

      # Same as Mailxoft.verify_webhook.
      def verify(raw_body, headers, secret, tolerance: Webhook::DEFAULT_TOLERANCE)
        Webhook.verify(raw_body, headers, secret, tolerance: tolerance)
      end
    end
  end
end
