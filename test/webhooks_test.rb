# frozen_string_literal: true

require "test_helper"

class WebhooksTest < Minitest::Test
  SECRET = "whsec_test_secret"
  EVENT = {
    "id" => "evt_01",
    "type" => "email.delivered",
    "created_at" => "2026-12-08T10:15:30.000Z",
    "data" => { "email_id" => "em_01", "from" => "Acme <no-reply@example.com>", "to" => ["you@example.com"],
                "subject" => "Hi", "tags" => {} }
  }.freeze
  BODY = JSON.generate(EVENT)

  # Builds a Mailxoft-Signature header the way the server does.
  def sign(payload, timestamp = Time.now.to_i, key = SECRET)
    "t=#{timestamp},v1=#{OpenSSL::HMAC.hexdigest('SHA256', key, "#{timestamp}.#{payload}")}"
  end

  def failure(*args, **options)
    Mailxoft.verify_webhook(*args, **options)
    flunk "Expected Mailxoft::WebhookError"
  rescue Mailxoft::WebhookError => e
    e
  end

  def test_returns_the_parsed_event_for_a_valid_signature
    assert_equal EVENT, Mailxoft.verify_webhook(BODY, { "Mailxoft-Signature" => sign(BODY) }, SECRET)
  end

  def test_reads_the_header_in_any_case_and_style
    signature = sign(BODY)
    %w[mailxoft-signature MAILXOFT-SIGNATURE Mailxoft-Signature HTTP_MAILXOFT_SIGNATURE].each do |name|
      assert_equal EVENT, Mailxoft.verify_webhook(BODY, { name => signature }, SECRET)
    end
    # A header given as a list, and (name, value) pairs.
    assert_equal EVENT, Mailxoft.verify_webhook(BODY, { "mailxoft-signature" => [signature] }, SECRET)
    assert_equal EVENT, Mailxoft.verify_webhook(BODY, [["mailxoft-signature", signature]], SECRET)
  end

  def test_accepts_a_binary_body
    headers = { "mailxoft-signature" => sign(BODY) }
    assert_equal EVENT, Mailxoft.verify_webhook(BODY.b, headers, SECRET)
  end

  def test_accepts_any_matching_v1_value
    good = sign(BODY)
    other = sign(BODY, Time.now.to_i, "whsec_old_secret")
    header = "#{other},v1=#{good.split('v1=')[1]}"
    assert_equal EVENT, Mailxoft.verify_webhook(BODY, { "mailxoft-signature" => header }, SECRET)
  end

  def test_refuses_a_bad_signature
    headers = { "mailxoft-signature" => sign(BODY, Time.now.to_i, "whsec_wrong") }
    assert_equal "invalid_signature", failure(BODY, headers, SECRET).code
  end

  def test_refuses_a_changed_body
    headers = { "mailxoft-signature" => sign(BODY) }
    assert_equal "invalid_signature", failure(BODY.sub("em_01", "em_02"), headers, SECRET).code
  end

  def test_refuses_an_old_timestamp_even_with_a_valid_signature
    headers = { "mailxoft-signature" => sign(BODY, Time.now.to_i - 301) }
    assert_equal "timestamp_out_of_range", failure(BODY, headers, SECRET).code
    # A wider tolerance lets it through.
    assert_equal EVENT, Mailxoft.verify_webhook(BODY, headers, SECRET, tolerance: 600)
  end

  def test_refuses_a_missing_header
    assert_equal "missing_signature", failure(BODY, {}, SECRET).code
    assert_equal "missing_signature", failure(BODY, { "content-type" => "application/json" }, SECRET).code
  end

  def test_refuses_a_malformed_header
    ["garbage", "t=#{Time.now.to_i}", "v1=abc", "t=#{Time.now.to_i},v1=not-hex"].each do |header|
      assert_equal "invalid_signature", failure(BODY, { "mailxoft-signature" => header }, SECRET).code
    end
  end

  def test_refuses_a_timestamp_with_too_many_digits
    ["1" * 16, "9" * 5000].each do |timestamp|
      header = "t=#{timestamp},v1=#{'a' * 64}"
      assert_equal "invalid_signature", failure(BODY, { "mailxoft-signature" => header }, SECRET).code
    end
  end

  def test_refuses_a_signed_body_that_is_not_an_event
    ["hello", JSON.generate({ "hello" => "world" })].each do |payload|
      headers = { "mailxoft-signature" => sign(payload) }
      assert_equal "invalid_payload", failure(payload, headers, SECRET).code
    end
  end

  def test_raises_an_argument_error_when_the_secret_is_missing
    error = assert_raises(ArgumentError) { Mailxoft.verify_webhook(BODY, {}, "") }
    assert_match(/secret is required/, error.message)
  end
end
