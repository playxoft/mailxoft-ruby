# frozen_string_literal: true

module Mailxoft
  module Resources
    # /v1/templates. Templates can be found by ID or slug. Needs a full access key.
    class Templates < Base
      def list(params = {}, **fields)
        @http.request("GET", "/templates", query: merge(params, fields))
      end

      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # Fields: name, subject, html, and optionally slug, description, text, use_layout, samples.
      def create(params = {}, **fields)
        @http.request("POST", "/templates", body: merge(params, fields))
      end

      # By ID (tpl_...) or slug.
      def get(id_or_slug)
        @http.request("GET", item_path("templates", id_or_slug))
      end

      # A change to the subject, HTML, text or samples saves a new version.
      def update(id_or_slug, params = {}, **fields)
        @http.request("PATCH", item_path("templates", id_or_slug), body: merge(params, fields))
      end

      def delete(id_or_slug)
        delete_item(item_path("templates", id_or_slug), id_or_slug)
      end

      # Renders the current version with variables like a send would, without sending. Safe to retry.
      def render(id_or_slug, params = {}, **fields)
        @http.request("POST", item_path("templates", id_or_slug, "/render"), body: merge(params, fields),
                                                                              safe_to_retry: true)
      end
    end
  end
end
