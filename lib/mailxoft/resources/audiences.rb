# frozen_string_literal: true

module Mailxoft
  module Resources
    # /v1/audiences. List an audience's contacts with contacts.list(audience_id: ...).
    # Needs a full access key.
    class Audiences < Base
      def list(params = {}, **fields)
        @http.request("GET", "/audiences", query: merge(params, fields))
      end

      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # Fields: name, and optionally description.
      def create(params = {}, **fields)
        @http.request("POST", "/audiences", body: merge(params, fields))
      end

      def get(audience_id)
        @http.request("GET", item_path("audiences", audience_id))
      end

      def update(audience_id, params = {}, **fields)
        @http.request("PATCH", item_path("audiences", audience_id), body: merge(params, fields))
      end

      # The contacts stay.
      def delete(audience_id)
        delete_item(item_path("audiences", audience_id), audience_id)
      end

      # Up to 500 contact_ids and emails in all. Emails that are not contacts yet become
      # contacts. Adding a contact twice changes nothing, so this is safe to retry.
      def add_contacts(audience_id, params = {}, **fields)
        @http.request("POST", item_path("audiences", audience_id, "/contacts"), body: merge(params, fields),
                                                                                 safe_to_retry: true)
      end

      # By contact ID or email. The contact itself stays.
      def remove_contact(audience_id, contact_id_or_email)
        @http.request("DELETE", item_path("audiences", audience_id, item_path("contacts", contact_id_or_email)))
      end
    end
  end
end
