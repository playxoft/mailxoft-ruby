# frozen_string_literal: true

module Mailxoft
  module Resources
    # /v1/domains. Needs a full access key.
    class Domains < Base
      # One page, newest first.
      def list(params = {}, **fields)
        @http.request("GET", "/domains", query: merge(params, fields))
      end

      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # Adds a domain (name, and optionally purpose) and answers with the DNS records to add.
      def create(params = {}, **fields)
        @http.request("POST", "/domains", body: merge(params, fields))
      end

      def get(domain_id)
        @http.request("GET", item_path("domains", domain_id))
      end

      # Checks the domain now (Amazon SES and DNS). Safe to retry.
      def verify(domain_id)
        @http.request("POST", item_path("domains", domain_id, "/verify"), safe_to_retry: true)
      end

      # Adds the DNS records to the domain's Cloudflare zone, when the instance manages it.
      def auto_dns(domain_id)
        @http.request("POST", item_path("domains", domain_id, "/auto-dns"))
      end

      def delete(domain_id)
        delete_item(item_path("domains", domain_id), domain_id)
      end
    end
  end
end
