# frozen_string_literal: true

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

require "minitest/autorun"
require "mailxoft"

# A fake HTTP layer: records every request and answers with the given responders, in order.
# Responders get the Net::HTTP request and return a FakeResponse, or raise like Net::HTTP.
class FakeApi
  Call = Struct.new(:method, :url, :headers, :body, :raw_body, :timeouts)

  class FakeResponse
    attr_reader :code, :body

    def initialize(status, body, headers = {})
      @code = status.to_s
      @body = body
      @headers = {}
      headers.each { |name, value| @headers[name.downcase] = value }
    end

    def [](name)
      @headers[name.downcase]
    end
  end

  # Stands in for a Net::HTTP connection.
  class Connection
    attr_accessor :use_ssl, :open_timeout, :read_timeout, :write_timeout

    def initialize(api, uri)
      @api = api
      @uri = uri
    end

    def request(request)
      @api.handle(request, @uri, [open_timeout, read_timeout, write_timeout])
    end
  end

  attr_reader :calls, :responders, :delays

  def initialize
    @calls = []
    @responders = []
    @delays = []
  end

  def connection(uri)
    Connection.new(self, uri)
  end

  def handle(request, uri, timeouts)
    headers = {}
    request.each_header { |name, value| headers[name] = value }
    url = "#{uri.scheme}://#{uri.host}#{request.path}"
    body = request.body && !request.body.empty? ? JSON.parse(request.body) : nil
    @calls << Call.new(request.method, url, headers, body, request.body, timeouts)
    responder = @responders[@calls.length - 1]
    raise "Unexpected request ##{@calls.length} to #{url}" unless responder

    responder.call(request)
  end
end

# Swaps the HTTP client's Net::HTTP object, sleep and jitter for FakeTransport.api, when one is set.
module FakeTransport
  class << self
    attr_accessor :api
  end

  private

  def net_http(uri)
    FakeTransport.api ? FakeTransport.api.connection(uri) : super
  end

  def pause(seconds)
    FakeTransport.api ? FakeTransport.api.delays << seconds : super
  end

  # No jitter, so the waits are exact.
  def jitter
    FakeTransport.api ? 0.0 : super
  end
end
Mailxoft::HttpClient.prepend(FakeTransport)

module Answers
  TEST_KEY = "mx_test_abc123"
  LIVE_KEY = "mx_live_0123456789abcdefghijABCDEFGHIJ"
  EMAIL = {
    "from" => "Acme <no-reply@example.com>",
    "to" => "you@example.com",
    "subject" => "Hello",
    "text" => "Hi there"
  }.freeze
  SENT = { "id" => "em_1", "status" => "queued" }.freeze

  def raw(status, text, headers = {})
    ->(_request) { FakeApi::FakeResponse.new(status, text, headers) }
  end

  def answer(status, body, headers = {})
    raw(status, JSON.generate(body), { "Content-Type" => "application/json" }.merge(headers))
  end

  def api_error(status, code, headers = {}, details: nil)
    error = { "code" => code, "message" => "Error #{code}", "docs" => "/docs/errors##{code}" }
    error["details"] = details if details
    answer(status, { "error" => error }, headers)
  end

  def network_error
    ->(_request) { raise Errno::ECONNREFUSED, "connect(2)" }
  end

  def timeout_error
    ->(_request) { raise Net::ReadTimeout }
  end
end

# Clears the MAILXOFT_* environment and puts a FakeApi in front of every request.
class MailxoftTest < Minitest::Test
  include Answers

  ENV_NAMES = %w[MAILXOFT_API_KEY MAILXOFT_API_URL].freeze

  def setup
    @saved_env = ENV_NAMES.map { |name| [name, ENV[name]] }
    ENV_NAMES.each { |name| ENV.delete(name) }
    @api = FakeApi.new
    FakeTransport.api = @api
  end

  def teardown
    FakeTransport.api = nil
    @saved_env.each { |name, value| value.nil? ? ENV.delete(name) : ENV[name] = value }
  end

  def answers(*responders)
    @api.responders.concat(responders)
    @api
  end

  def client(**options)
    Mailxoft::Client.new(**{ api_key: TEST_KEY, base_url: "https://mail.example.com" }.merge(options))
  end

  def catch_error(error_class = Mailxoft::Error)
    yield
    flunk "Expected #{error_class} to be raised"
  rescue error_class => e
    e
  end
end
