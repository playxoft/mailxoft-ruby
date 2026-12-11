# frozen_string_literal: true

module Mailxoft
  module Resources
    # /v1/inbound/addresses
    class InboundAddresses < Base
      def list(params = {}, **fields)
        @http.request("GET", "/inbound/addresses", query: merge(params, fields))
      end

      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # Fields: address, and optionally description, forward_to, enabled.
      def create(params = {}, **fields)
        @http.request("POST", "/inbound/addresses", body: merge(params, fields))
      end

      def get(address_id)
        @http.request("GET", item_path("inbound/addresses", address_id))
      end

      # forward_to: nil turns forwarding off.
      def update(address_id, params = {}, **fields)
        @http.request("PATCH", item_path("inbound/addresses", address_id), body: merge(params, fields))
      end

      def delete(address_id)
        delete_item(item_path("inbound/addresses", address_id), address_id)
      end
    end

    # /v1/inbound/emails
    class InboundEmails < Base
      # Filters: limit, cursor, address_id, unread (true: only unread), q.
      def list(params = {}, **fields)
        @http.request("GET", "/inbound/emails", query: merge(params, fields))
      end

      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # With signed download links (valid for one hour). Does not mark it read.
      def get(email_id)
        @http.request("GET", item_path("inbound/emails", email_id))
      end

      def mark_read(email_id)
        @http.request("POST", item_path("inbound/emails", email_id, "/read"), safe_to_retry: true)
      end
    end

    # Receiving email. Needs a full access key.
    class Inbound
      attr_reader :addresses, :emails

      def initialize(http)
        @addresses = InboundAddresses.new(http)
        @emails = InboundEmails.new(http)
      end

      def inspect
        "#<#{self.class.name}>"
      end
    end
  end
end
