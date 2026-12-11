# frozen_string_literal: true

require "test_helper"

class ConfigTest < MailxoftTest
  def first_call(**options)
    api = answers(answer(200, SENT))
    Mailxoft::Client.new(**options).emails.send(from: "hello@example.com", to: "you@example.com", subject: "Hi",
                                                text: "Hi")
    api.calls.first
  end

  def test_default_base_url_is_the_hosted_mailxoft
    assert_equal "https://mail.playxoft.com", Mailxoft::DEFAULT_BASE_URL
  end

  def test_reads_the_key_from_the_environment_and_uses_the_hosted_mailxoft
    ENV["MAILXOFT_API_KEY"] = TEST_KEY
    call = first_call
    assert_equal "https://mail.playxoft.com/v1/emails", call.url
    assert_equal "Bearer #{TEST_KEY}", call.headers["authorization"]
  end

  def test_reads_a_self_hosted_url_from_the_environment
    ENV["MAILXOFT_API_KEY"] = TEST_KEY
    ENV["MAILXOFT_API_URL"] = "https://mail.example.com/v1/"
    assert_equal "https://mail.example.com/v1/emails", first_call.url
  end

  def test_prefers_the_arguments_over_the_environment
    ENV["MAILXOFT_API_KEY"] = TEST_KEY
    ENV["MAILXOFT_API_URL"] = "https://env.example.com"
    call = first_call(api_key: LIVE_KEY, base_url: "https://mail.example.com")
    assert_equal "https://mail.example.com/v1/emails", call.url
    assert_equal "Bearer #{LIVE_KEY}", call.headers["authorization"]
  end

  def test_treats_empty_arguments_and_variables_as_not_set
    ENV["MAILXOFT_API_KEY"] = "  #{TEST_KEY}\n"
    ENV["MAILXOFT_API_URL"] = ""
    call = first_call(api_key: "", base_url: nil)
    assert_equal "https://mail.playxoft.com/v1/emails", call.url
    assert_equal "Bearer #{TEST_KEY}", call.headers["authorization"]
  end

  def test_normalizes_the_base_url
    ["https://mail.example.com", "https://mail.example.com/", "https://mail.example.com/v1",
     "https://mail.example.com/v1/", " https://mail.example.com// "].each do |given|
      assert_equal "https://mail.example.com", Mailxoft::Client.new(api_key: TEST_KEY, base_url: given).base_url
    end
  end

  def test_refuses_a_base_url_that_is_not_a_full_url
    ["acme.test", "ftp://acme.test", "https://:443", "https://exa mple.test"].each do |given|
      error = assert_raises(ArgumentError) { Mailxoft::Client.new(api_key: TEST_KEY, base_url: given) }
      assert_match(/is not a full URL/, error.message)
      refute_includes error.message, given
    end
  end

  def test_says_when_the_key_and_url_variables_look_swapped
    ENV["MAILXOFT_API_URL"] = LIVE_KEY
    error = assert_raises(ArgumentError) { Mailxoft::Client.new(api_key: TEST_KEY) }
    assert_match(/not swapped/, error.message)
    refute_includes error.message, LIVE_KEY
  end

  def test_allows_plain_http_only_for_localhost
    ["http://localhost:8787", "http://LOCALHOST", "http://127.0.0.1:8787", "http://[::1]:8787"].each do |given|
      assert_equal given, Mailxoft::Client.new(api_key: TEST_KEY, base_url: given).base_url
    end
    ["http://mail.example.com", "http://localhost.example.com", "http://10.0.0.1"].each do |given|
      error = assert_raises(ArgumentError) { Mailxoft::Client.new(api_key: TEST_KEY, base_url: given) }
      assert_match(%r{must start with https://}, error.message)
      refute_includes error.message, given
    end
  end

  def test_explains_a_missing_key
    error = assert_raises(ArgumentError) { Mailxoft::Client.new }
    assert_match(/\AMailxoft: no API key\. Set the MAILXOFT_API_KEY environment variable/, error.message)
  end

  def test_explains_a_key_that_does_not_look_right
    {
      "sk_live_123" => /Keys start with mx_live_ or mx_test_\.\z/,
      "Bearer #{LIVE_KEY}" => /Leave out "Bearer "/,
      "whsec_abc123" => /webhook signing secret/,
      %("#{LIVE_KEY}") => /Remove the quotes/
    }.each do |key, message|
      error = assert_raises(ArgumentError) { Mailxoft::Client.new(api_key: key) }
      assert_match message, error.message
    end
  end

  def test_never_puts_the_key_in_the_message
    secret = "sk_live_super_secret_value"
    error = assert_raises(ArgumentError) { Mailxoft::Client.new(api_key: secret) }
    assert_match(/does not look right/, error.message)
    refute_includes error.message, secret
  end

  def test_never_shows_the_key_in_inspect
    client = Mailxoft::Client.new(api_key: LIVE_KEY)
    refute_includes client.inspect, LIVE_KEY
    refute_includes client.emails.inspect, LIVE_KEY
    refute_includes client.inbound.inspect, LIVE_KEY
  end
end
