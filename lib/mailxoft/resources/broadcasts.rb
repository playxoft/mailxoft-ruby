# frozen_string_literal: true

module Mailxoft
  module Resources
    # /v1/broadcasts. Needs a full access key.
    class Broadcasts < Base
      def list(params = {}, **fields)
        @http.request("GET", "/broadcasts", query: merge(params, fields))
      end

      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # Saves a draft. Only the name is needed.
      def create(params = {}, **fields)
        @http.request("POST", "/broadcasts", body: merge(params, fields))
      end

      # With its content and stats.
      def get(broadcast_id)
        @http.request("GET", item_path("broadcasts", broadcast_id))
      end

      # Drafts, scheduled and paused broadcasts only. nil clears a field.
      def update(broadcast_id, params = {}, **fields)
        @http.request("PATCH", item_path("broadcasts", broadcast_id), body: merge(params, fields))
      end

      # Drafts only.
      def delete(broadcast_id)
        delete_item(item_path("broadcasts", broadcast_id), broadcast_id)
      end

      # Sends now, or schedules with scheduled_at; resumes a paused broadcast.
      # Not retried: a send whose answer was lost may have started. Check with get before
      # sending again.
      def send(broadcast_id, params = {}, **fields)
        @http.request("POST", item_path("broadcasts", broadcast_id, "/send"), body: merge(params, fields))
      end

      # Same as send(broadcast_id, scheduled_at: time). Takes a Time too.
      def schedule(broadcast_id, scheduled_at)
        send(broadcast_id, scheduled_at: scheduled_at)
      end

      # Stops a scheduled, sending or paused broadcast.
      def cancel(broadcast_id)
        @http.request("POST", item_path("broadcasts", broadcast_id, "/cancel"))
      end
    end
  end
end
