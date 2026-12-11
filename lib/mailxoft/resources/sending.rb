# frozen_string_literal: true

module Mailxoft
  module Resources
    # GET /v1/analytics.
    class Analytics < Base
      # Sent, delivered, bounced and complained recipients, and opens and clicks (unique and
      # total) with rates, for a range of UTC days (at most 90).
      # Filters: from (first day, e.g. "2026-12-01"), to, tag ("name:value"), group_by: "day".
      def get(params = {}, **fields)
        @http.request("GET", "/analytics", query: merge(params, fields))
      end
    end

    # A send always carries an idempotency key, so a retry never emails a second code or link.
    # A verify is never retried: a retry could use up a code that already worked.

    # One-time codes: /v1/otp.
    class Otp < Base
      # POST /v1/otp/send. Fields: email, purpose, from, and optionally length, expires_in,
      # template, app_name. With a test key (mx_test_...) the answer has "test_code".
      def send(params = {}, idempotency_key: nil, **fields)
        @http.request("POST", "/otp/send", body: merge(params, fields),
                                           idempotency_key: idempotency_key || new_idempotency_key)
      end

      # POST /v1/otp/verify with email, purpose and code. "reason" says why a code did not work.
      def verify(params = {}, **fields)
        @http.request("POST", "/otp/verify", body: merge(params, fields))
      end

      # Shortcut for otp.verify(...)["valid"].
      def valid?(params = {}, **fields)
        verify(params, **fields)["valid"] == true
      end
    end

    # Sign-in links: /v1/magic-links.
    class MagicLinks < Base
      # POST /v1/magic-links/send. Fields: email, purpose, redirect_url, from, and optionally
      # expires_in, app_name. With a test key (mx_test_...) the answer has "test_token".
      def send(params = {}, idempotency_key: nil, **fields)
        @http.request("POST", "/magic-links/send", body: merge(params, fields),
                                                   idempotency_key: idempotency_key || new_idempotency_key)
      end

      # POST /v1/magic-links/verify with token (and optionally purpose). On success the
      # answer has the "email".
      def verify(params = {}, **fields)
        @http.request("POST", "/magic-links/verify", body: merge(params, fields))
      end
    end
  end
end
