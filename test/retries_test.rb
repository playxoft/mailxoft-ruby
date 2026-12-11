# frozen_string_literal: true

require "test_helper"

class RetriesTest < MailxoftTest
  def test_waits_for_retry_after_on_429_then_retries_with_the_same_idempotency_key
    api = answers(api_error(429, "rate_limited", { "Retry-After" => "2" }), answer(200, SENT))
    assert_equal SENT, client.emails.send(EMAIL)
    assert_equal [2], api.delays
    first, second = api.calls
    refute_empty first.headers["idempotency-key"]
    assert_equal first.headers["idempotency-key"], second.headers["idempotency-key"]
  end

  def test_does_not_wait_for_a_retry_after_over_60_seconds
    api = answers(api_error(429, "quota_exceeded_daily", { "Retry-After" => "3600" }))
    error = catch_error { client.emails.send(EMAIL) }
    assert_equal ["quota_exceeded_daily", 3600], [error.code, error.retry_after]
    assert_equal 1, api.calls.length
  end

  def test_retries_5xx_with_exponential_backoff
    api = answers(api_error(500, "internal_error"), api_error(502, "ses_error"), answer(200, { "id" => "em_1" }))
    assert_equal({ "id" => "em_1" }, client.emails.get("em_1"))
    # Half the backoff with no jitter: 0.25 s, then 0.5 s.
    assert_equal [0.25, 0.5], api.delays
    assert_equal 3, api.calls.length
  end

  def test_gives_up_after_max_retries_and_raises_the_last_error
    api = answers(api_error(503, "internal_error"), api_error(503, "internal_error"))
    error = catch_error { client(max_retries: 1).emails.get("em_1") }
    assert_equal [503, "internal_error"], [error.status, error.code]
    assert_equal 2, api.calls.length
  end

  def test_does_not_retry_4xx_errors
    api = answers(api_error(422, "validation_error"))
    assert_equal "validation_error", catch_error { client.emails.send(EMAIL) }.code
    assert_equal 1, api.calls.length
  end

  def test_does_not_retry_a_post_without_an_idempotency_key
    api = answers(api_error(500, "internal_error"))
    error = catch_error { client.otp.verify(email: "you@example.com", purpose: "login", code: "123456") }
    assert_equal 500, error.status
    assert_equal 1, api.calls.length
  end

  def test_retries_an_otp_send_with_the_same_idempotency_key
    otp = { "id" => "otp_1", "expires_at" => "2026-12-08T10:10:00.000Z" }
    api = answers(api_error(500, "internal_error"), answer(200, otp))
    assert_equal otp, client.otp.send(email: "you@example.com", purpose: "login", from: "Acme <no-reply@example.com>")
    first, second = api.calls
    assert_equal first.headers["idempotency-key"], second.headers["idempotency-key"]
  end

  def test_uses_the_given_idempotency_key
    api = answers(answer(200, SENT))
    client.emails.send(EMAIL, idempotency_key: "order-1234-receipt")
    assert_equal "order-1234-receipt", api.calls.first.headers["idempotency-key"]
    refute api.calls.first.body.key?("idempotency_key")
  end

  def test_makes_a_new_key_for_each_call
    api = answers(answer(200, SENT), answer(200, SENT))
    mail = client
    2.times { mail.emails.send(EMAIL) }
    refute_equal api.calls[0].headers["idempotency-key"], api.calls[1].headers["idempotency-key"]
  end

  def test_retries_validate_which_changes_nothing
    api = answers(api_error(500, "internal_error"), answer(200, { "email" => "you@example.com", "valid" => true }))
    assert_equal true, client.validate("you@example.com")["valid"]
    assert_equal 2, api.calls.length
  end

  def test_retries_network_errors_and_timeouts
    api = answers(network_error, timeout_error, answer(200, SENT))
    assert_equal SENT, client.emails.send(EMAIL)
    assert_equal 3, api.calls.length
  end

  def test_max_retries_0_turns_retries_off
    api = answers(api_error(500, "internal_error"))
    catch_error { client(max_retries: 0).emails.get("em_1") }
    assert_equal 1, api.calls.length
  end
end

class LostAnswerTest < MailxoftTest
  def still_running
    answer(409, { "error" => { "code" => "idempotency_conflict", "message" => "Still running.",
                               "details" => { "reason" => "in_progress" } } })
  end

  def test_waits_while_the_first_try_is_still_running_then_gets_its_answer
    api = answers(network_error, still_running, still_running, answer(200, SENT))
    assert_equal SENT, client(max_retries: 1).emails.send(EMAIL)
    # 0.25 s after the network error, then the still-running backoff: 0.25 s, then 0.5 s.
    assert_equal [0.25, 0.25, 0.5], api.delays
    assert_equal 1, api.calls.map { |call| call.headers["idempotency-key"] }.uniq.length
  end

  def test_stops_waiting_after_a_bounded_number_of_tries
    api = answers(network_error, *Array.new(11) { still_running })
    error = catch_error { client(max_retries: 1).emails.send(EMAIL) }
    assert_equal [409, "idempotency_conflict"], [error.status, error.code]
    # The first try, one normal retry, then 10 more while it was still running.
    assert_equal 12, api.calls.length
  end

  def test_does_not_wait_on_a_still_running_409_when_no_answer_was_lost
    api = answers(still_running)
    catch_error { client.emails.send(EMAIL, idempotency_key: "order-1") }
    assert_equal 1, api.calls.length
  end

  def test_does_not_retry_other_idempotency_conflicts
    api = answers(network_error, api_error(409, "idempotency_conflict"))
    assert_equal "idempotency_conflict", catch_error { client.emails.send(EMAIL) }.code
    assert_equal 2, api.calls.length
  end

  def test_cancel_succeeds_when_the_email_turns_out_to_be_canceled
    api = answers(network_error, api_error(409, "email_not_cancelable"),
                  answer(200, { "id" => "em_1", "status" => "canceled" }))
    assert_equal({ "id" => "em_1", "status" => "canceled" }, client.emails.cancel("em_1"))
    assert_equal %w[DELETE DELETE GET], api.calls.map(&:method)
  end

  def test_cancel_raises_when_the_email_was_not_canceled
    api = answers(network_error, api_error(409, "email_not_cancelable"),
                  answer(200, { "id" => "em_1", "status" => "sent" }))
    assert_equal "email_not_cancelable", catch_error { client.emails.cancel("em_1") }.code
    assert_equal 3, api.calls.length
  end

  def test_cancel_does_not_look_up_the_email_when_no_answer_was_lost
    api = answers(api_error(409, "email_not_cancelable"))
    catch_error { client.emails.cancel("em_1") }
    assert_equal 1, api.calls.length
  end

  def test_delete_counts_not_found_as_done_after_a_lost_answer
    api = answers(timeout_error, api_error(404, "not_found"))
    assert_equal({ "id" => "con_1", "deleted" => true }, client.contacts.delete("con_1"))
    assert_equal 2, api.calls.length
  end

  def test_delete_raises_not_found_when_no_answer_was_lost
    answers(api_error(404, "not_found"))
    assert_equal "not_found", catch_error { client.contacts.delete("con_1") }.code
  end
end
