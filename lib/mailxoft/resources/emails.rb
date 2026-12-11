# frozen_string_literal: true

module Mailxoft
  module Resources
    # Send, schedule, list, get, reschedule and cancel emails: /v1/emails.
    class Emails < Base
      # POST /v1/emails. Answers right away with status "queued" (or "scheduled").
      #
      # Always sends an Idempotency-Key header. When you leave it out, the SDK makes one per
      # call, so its own retries never send twice. Pass your own (for example an order ID)
      # so that your code running twice never sends twice either.
      def send(params = {}, idempotency_key: nil, **fields)
        @http.request("POST", "/emails", body: merge(params, fields),
                                         idempotency_key: idempotency_key || new_idempotency_key)
      end

      # POST /v1/emails/batch. Up to 100 emails; if one is refused, none are sent.
      def batch(emails, idempotency_key: nil)
        @http.request("POST", "/emails/batch", body: emails.map { |email| merge(email, {}) },
                                               idempotency_key: idempotency_key || new_idempotency_key)
      end

      # GET /v1/emails/{id}, with body, recipients and event timeline.
      def get(email_id)
        @http.request("GET", item_path("emails", email_id))
      end

      # GET /v1/emails: one page, newest first.
      # Filters: limit, cursor, status, tag ("name:value"), from_date, opened, clicked.
      def list(params = {}, **fields)
        @http.request("GET", "/emails", query: merge(params, fields))
      end

      # Every email that matches the filters, newest first, fetching pages as you go.
      def list_all(params = {}, **fields, &block)
        paginate(merge(params, fields), block) { |page_params| list(page_params) }
      end

      # GET /v1/emails/{id}/opens: one page of the email's opens, newest first.
      def opens(email_id, params = {}, **fields)
        @http.request("GET", item_path("emails", email_id, "/opens"), query: merge(params, fields))
      end

      # GET /v1/emails/{id}/clicks: one page of the email's link clicks, newest first.
      def clicks(email_id, params = {}, **fields)
        @http.request("GET", item_path("emails", email_id, "/clicks"), query: merge(params, fields))
      end

      # PATCH /v1/emails/{id}: moves an email that is still "scheduled" to a new scheduled_at.
      def update(email_id, params = {}, **fields)
        @http.request("PATCH", item_path("emails", email_id), body: merge(params, fields))
      end

      # Same as update(email_id, scheduled_at: time). Takes a Time too.
      def reschedule(email_id, scheduled_at)
        update(email_id, scheduled_at: scheduled_at)
      end

      # DELETE /v1/emails/{id}: cancels an email that is still "scheduled".
      #
      # If a try got no answer, it may have canceled the email anyway, and the retry then
      # fails with email_not_cancelable. In that case the email is fetched, and the call
      # succeeds when it is "canceled".
      def cancel(email_id)
        after_lost_answer = lambda do |error|
          next nil unless error.code == "email_not_cancelable"

          email = begin
            get(email_id)
          rescue Error
            nil # The original error is the clearer one to raise.
          end
          email && email["status"] == "canceled" ? { "id" => email["id"], "status" => "canceled" } : nil
        end
        @http.request("DELETE", item_path("emails", email_id), after_lost_answer: after_lost_answer)
      end
    end
  end
end
