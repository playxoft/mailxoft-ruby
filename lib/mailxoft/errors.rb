# frozen_string_literal: true

module Mailxoft
  # Raised for every failed API call, after retries.
  #
  # - status: the HTTP status, or 0 when no answer arrived (network error or timeout).
  # - code: the API error code, e.g. "domain_not_verified", or one of the SDK's own:
  #   "network_error", "timeout" or "unexpected_response".
  # - message: a readable explanation.
  # - docs: where the docs explain this code. Empty for the SDK's own codes.
  # - details: extra information when the API sends it, e.g. each validation problem.
  # - request_id: the x-request-id (or Cloudflare cf-ray) header, handy for support.
  # - retry_after: seconds to wait before trying again, from the Retry-After header.
  class Error < StandardError
    attr_reader :status, :code, :docs, :details, :request_id, :retry_after

    def initialize(message = nil, status: 0, code: "", docs: "", details: nil, request_id: nil, retry_after: nil)
      super(message)
      @status = status
      @code = code
      @docs = docs
      @details = details
      @request_id = request_id
      @retry_after = retry_after
    end
  end

  # Raised by Mailxoft.verify_webhook when a request did not come from Mailxoft, or is too old.
  # code is "missing_signature", "invalid_signature", "timestamp_out_of_range" or "invalid_payload".
  class WebhookError < StandardError
    attr_reader :code

    def initialize(message = nil, code: "invalid_signature")
      super(message)
      @code = code
    end
  end
end
