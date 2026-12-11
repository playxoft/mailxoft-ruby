# frozen_string_literal: true

require "test_helper"

class RequestsTest < MailxoftTest
  def test_sends_the_key_as_a_bearer_token_with_json_headers
    api = answers(answer(200, SENT))
    client.emails.send(EMAIL)
    call = api.calls.first
    assert_equal "POST", call.method
    assert_equal "https://mail.example.com/v1/emails", call.url
    assert_equal "Bearer #{TEST_KEY}", call.headers["authorization"]
    assert_equal "application/json", call.headers["accept"]
    assert_equal "application/json", call.headers["content-type"]
    assert_equal "mailxoft-ruby/#{Mailxoft::VERSION}", call.headers["user-agent"]
    assert_equal [30, 30, 30], call.timeouts
  end

  def test_sends_no_body_and_no_content_type_on_a_get
    api = answers(answer(200, { "id" => "em_1" }))
    client.emails.get("em_1")
    assert_nil api.calls.first.raw_body
    refute api.calls.first.headers.key?("content-type")
  end

  def test_encodes_the_body_as_json
    api = answers(answer(200, SENT))
    client.emails.send(
      from: "Acme <no-reply@example.com>",
      to: ["you@example.com"],
      subject: "Café",
      html: "<p>Hi</p>",
      tags: { type: "welcome" },
      scheduled_at: Time.new(2026, 12, 10, 9, 0, 0, "+05:30")
    )
    expected = {
      "from" => "Acme <no-reply@example.com>",
      "to" => ["you@example.com"],
      "subject" => "Café",
      "html" => "<p>Hi</p>",
      "tags" => { "type" => "welcome" },
      "scheduled_at" => "2026-12-10T09:00:00+05:30"
    }
    assert_equal expected, api.calls.first.body
  end

  def test_accepts_a_hash_and_keyword_arguments_together
    api = answers(answer(200, SENT))
    client.emails.send({ "from" => "Acme <no-reply@example.com>", to: "you@example.com" }, subject: "Hi", text: "Hi")
    expected = { "from" => "Acme <no-reply@example.com>", "to" => "you@example.com", "subject" => "Hi", "text" => "Hi" }
    assert_equal expected, api.calls.first.body
  end

  def test_accepts_a_hash_with_symbol_keys
    api = answers(answer(200, SENT))
    client.emails.send({ from: "Acme <no-reply@example.com>", to: "you@example.com", subject: "Hi", text: "Hi" })
    assert_equal "Acme <no-reply@example.com>", api.calls.first.body["from"]
  end

  def test_keeps_nil_in_a_body_so_it_can_clear_a_field
    api = answers(answer(200, { "id" => "aud_1" }))
    client.audiences.update("aud_1", description: nil)
    assert_equal({ "description" => nil }, api.calls.first.body)
  end

  def test_encodes_query_values
    api = answers(answer(200, { "data" => [], "next_cursor" => nil }))
    client.emails.list(status: "bounced", tag: "type:auth", from_date: Date.new(2026, 12, 1), opened: true,
                       clicked: false, limit: 20, cursor: nil)
    assert_equal "https://mail.example.com/v1/emails?status=bounced&tag=type%3Aauth&from_date=2026-12-01" \
                 "&opened=true&clicked=false&limit=20", api.calls.first.url
  end

  def test_encodes_ids_in_the_path
    api = answers(answer(200, { "id" => "con_1" }))
    client.contacts.get("ada+news@example.com")
    assert_equal "https://mail.example.com/v1/contacts/ada%2Bnews%40example.com", api.calls.first.url
  end

  def test_refuses_an_empty_id_before_calling_the_api
    mail = client
    [
      -> { mail.emails.get("") },
      -> { mail.contacts.get("  ") },
      -> { mail.templates.delete(nil) },
      -> { mail.audiences.remove_contact("aud_1", "") },
      -> { mail.webhooks.delivery("whe_1", "") }
    ].each do |call|
      error = assert_raises(ArgumentError) { call.call }
      assert_match(/the ID is empty/, error.message)
    end
    assert_empty @api.calls
  end

  def test_returns_nil_for_an_empty_success_body
    answers(raw(204, ""))
    assert_nil client.emails.get("em_1")
  end
end

class ErrorsTest < MailxoftTest
  def test_maps_the_error_body_and_headers
    details = [{ "index" => 1, "path" => "to", "message" => "Use you@example.com." }]
    answers(api_error(422, "validation_error", { "x-request-id" => "req_123" }, details: details))
    error = catch_error { client.emails.send(EMAIL) }
    assert_equal 422, error.status
    assert_equal "validation_error", error.code
    assert_equal "Error validation_error", error.message
    assert_equal "/docs/errors#validation_error", error.docs
    assert_equal details, error.details
    assert_equal "req_123", error.request_id
    assert_nil error.retry_after
  end

  def test_falls_back_to_cf_ray_for_the_request_id_and_reads_retry_after
    answers(api_error(429, "quota_exceeded_daily", { "cf-ray" => "abc-LHR", "Retry-After" => "3600" }))
    error = catch_error { client.emails.send(EMAIL) }
    assert_equal ["quota_exceeded_daily", "abc-LHR", 3600], [error.code, error.request_id, error.retry_after]
  end

  def test_reads_retry_after_as_an_http_date
    assert_equal 0, Mailxoft::HttpClient.parse_retry_after("Wed, 21 Oct 2015 07:28:00 GMT")
    assert_in_delta 120, Mailxoft::HttpClient.parse_retry_after((Time.now + 120).httpdate), 2
    assert_nil Mailxoft::HttpClient.parse_retry_after("soon")
    assert_equal 1.5, Mailxoft::HttpClient.parse_retry_after("1.5")
  end

  def test_passes_unknown_codes_through
    answers(api_error(400, "some_new_code"))
    assert_equal "some_new_code", catch_error { client.emails.get("em_1") }.code
  end

  def test_reports_an_html_error_page_as_unexpected_response
    answers(raw(404, "<html>Not here</html>", { "Content-Type" => "text/html" }))
    error = catch_error { client.emails.get("em_1") }
    assert_equal [404, "unexpected_response", ""], [error.status, error.code, error.docs]
  end

  def test_reports_a_success_that_is_not_json_as_unexpected_response
    answers(raw(200, "OK"))
    error = catch_error { client.emails.get("em_1") }
    assert_equal [200, "unexpected_response"], [error.status, error.code]
  end

  def test_reports_a_network_error_with_status_0
    answers(network_error)
    error = catch_error { client(max_retries: 0).emails.get("em_1") }
    assert_equal [0, "network_error"], [error.status, error.code]
    assert_match(/Could not reach Mailxoft/, error.message)
  end

  def test_reports_a_timeout_with_status_0
    answers(timeout_error)
    error = catch_error { client(max_retries: 0, timeout: 5).emails.get("em_1") }
    assert_equal [0, "timeout"], [error.status, error.code]
    assert_equal "No answer from Mailxoft within 5 seconds.", error.message
  end
end
