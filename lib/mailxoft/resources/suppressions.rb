# frozen_string_literal: true

module Mailxoft
  module Resources
    # /v1/suppressions: addresses the workspace never sends to. Needs a full access key.
    class Suppressions < Base
      # Filters: limit, cursor, reason, q.
      def list(params = {}, **fields)
        @http.request("GET", "/suppressions", query: merge(params, fields))
      end

      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # Up to 500 emails, reason "manual". Adding one twice changes nothing, so it is safe to retry.
      def add(params = {}, **fields)
        @http.request("POST", "/suppressions", body: merge(params, fields), safe_to_retry: true)
      end

      # By ID or email. not_found means the address is not suppressed.
      def get(id_or_email)
        @http.request("GET", item_path("suppressions", id_or_email))
      end

      # By ID or email: emails can go to it again.
      def remove(id_or_email)
        delete_item(item_path("suppressions", id_or_email), id_or_email)
      end
    end
  end
end
