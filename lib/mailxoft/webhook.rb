# frozen_string_literal: true

module Mailxoft
  # Checks that a webhook request really came from Mailxoft.
  #
  # Mailxoft signs every webhook with
  #   Mailxoft-Signature: t=<unix seconds>,v1=<hex HMAC-SHA256 of "<t>.<raw body>">
  # keyed with the endpoint secret (whsec_...) as UTF-8 text.
  module Webhook
    SIGNATURE_HEADER = "Mailxoft-Signature"
    DEFAULT_TOLERANCE = 300

    module_function

    # Checks the Mailxoft-Signature header against the raw body and returns the parsed event
    # (a Hash with string keys). Pass the body exactly as received, before any JSON parsing.
    # tolerance is how many seconds the signature's timestamp may be away from now.
    #
    # headers can be a Hash (any case), a Rack env or Rails request.headers.
    # Raises Mailxoft::WebhookError when the request is not from Mailxoft or is too old.
    def verify(raw_body, headers, secret, tolerance: DEFAULT_TOLERANCE)
      raise ArgumentError, "Mailxoft: the webhook signing secret is required." if secret.to_s.empty?

      header = read_header(headers)
      raise WebhookError.new("The Mailxoft-Signature header is missing.", code: "missing_signature") if header.to_s.empty?

      timestamp, signatures = parse_header(header)
      if timestamp.nil? || signatures.empty?
        raise WebhookError.new("The Mailxoft-Signature header is malformed.", code: "invalid_signature")
      end

      if (Time.now.to_i - timestamp).abs > tolerance
        raise WebhookError.new(
          "The signature timestamp is more than #{tolerance} seconds away from now.",
          code: "timestamp_out_of_range"
        )
      end

      body = raw_body.to_s.b
      expected = OpenSSL::HMAC.hexdigest("SHA256", secret.to_s, "#{timestamp}.".b + body)
      unless signatures.any? { |signature| secure_compare(expected, signature) }
        raise WebhookError.new("The signature does not match the body.", code: "invalid_signature")
      end

      event = parse_event(body)
      raise WebhookError.new("The body is not a Mailxoft webhook event.", code: "invalid_payload") unless event?(event)

      event
    end

    # The t value and every well formed v1 value of the header.
    def parse_header(header)
      timestamp = nil
      signatures = []
      header.split(",").each do |part|
        name, value = part.strip.split("=", 2)
        value = value.to_s
        # At most 15 digits: a longer value is no real timestamp.
        timestamp = value.to_i if name == "t" && value.match?(/\A[0-9]{1,15}\z/)
        signatures << value.downcase if name == "v1" && value.match?(/\A[0-9a-fA-F]{64}\z/)
      end
      [timestamp, signatures]
    end

    def read_header(headers)
      return nil if headers.nil?

      wanted = header_name(SIGNATURE_HEADER)
      headers.each do |name, value|
        return header_text(value) if !value.nil? && header_name(name) == wanted
      end
      nil
    end

    # A header name in one form, so "Mailxoft-Signature", "mailxoft-signature" and the Rack
    # style "HTTP_MAILXOFT_SIGNATURE" all match.
    def header_name(name)
      name.to_s.downcase.tr("_", "-").sub(/\Ahttp-/, "")
    end

    def header_text(value)
      value.is_a?(Array) ? value.join(",") : value.to_s
    end

    def parse_event(body)
      JSON.parse(body.dup.force_encoding(Encoding::UTF_8))
    rescue JSON::ParserError, EncodingError
      raise WebhookError.new("The body is not valid JSON.", code: "invalid_payload")
    end

    def event?(value)
      value.is_a?(Hash) && value["id"].is_a?(String) && value["type"].is_a?(String) &&
        value["created_at"].is_a?(String) && value["data"].is_a?(Hash)
    end

    # Compares in the same time whatever the input (OpenSSL.fixed_length_secure_compare needs Ruby 2.7).
    def secure_compare(left, right)
      return false unless left.bytesize == right.bytesize

      result = 0
      left.bytes.zip(right.bytes) { |a, b| result |= a ^ b }
      result.zero?
    end
  end
end
