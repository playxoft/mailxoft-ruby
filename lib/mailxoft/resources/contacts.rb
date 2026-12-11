# frozen_string_literal: true

module Mailxoft
  module Resources
    # /v1/contacts. Contacts can be found by ID or email. Needs a full access key.
    class Contacts < Base
      # Filters: limit, cursor, audience_id, status ("all", "subscribed", "unsubscribed"), q.
      def list(params = {}, **fields)
        @http.request("GET", "/contacts", query: merge(params, fields))
      end

      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # Creates the contact, or updates the one with the same email (names sent are filled in,
      # fields are merged). The same call twice gives the same contact, so it is safe to retry.
      def create(params = {}, **fields)
        @http.request("POST", "/contacts", body: merge(params, fields), safe_to_retry: true)
      end

      # Like create for up to 500 contacts: contacts, and optionally audience_id and on_duplicate.
      def bulk(params = {}, **fields)
        @http.request("POST", "/contacts/bulk", body: merge(params, fields))
      end

      # By ID (con_...) or email.
      def get(id_or_email)
        @http.request("GET", item_path("contacts", id_or_email))
      end

      def update(id_or_email, params = {}, **fields)
        @http.request("PATCH", item_path("contacts", id_or_email), body: merge(params, fields))
      end

      def delete(id_or_email)
        delete_item(item_path("contacts", id_or_email), id_or_email)
      end

      # From the workspace, or one audience with audience_id. Safe to retry.
      def unsubscribe(id_or_email, params = {}, **fields)
        @http.request("POST", item_path("contacts", id_or_email, "/unsubscribe"), body: merge(params, fields),
                                                                                   safe_to_retry: true)
      end

      # Undoes an unsubscribe. Only when the person asked for it. Safe to retry.
      def resubscribe(id_or_email, params = {}, **fields)
        @http.request("POST", item_path("contacts", id_or_email, "/resubscribe"), body: merge(params, fields),
                                                                                   safe_to_retry: true)
      end
    end
  end
end
