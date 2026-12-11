# frozen_string_literal: true

require "test_helper"
require "socket"

# The real Net::HTTP path, against a tiny HTTP server on 127.0.0.1 (no outside network).
class TransportTest < Minitest::Test
  include Answers

  # Answers each connection with the response the handler returns, then closes it.
  class LocalServer
    attr_reader :port, :requests

    def initialize(&handler)
      @server = TCPServer.new("127.0.0.1", 0)
      @port = @server.addr[1]
      @requests = []
      @thread = Thread.new { serve(handler) }
    end

    def close
      @server.close
      @thread.join
    end

    private

    def serve(handler)
      loop do
        socket = @server.accept
        method, path = socket.gets.to_s.split(" ")
        headers = {}
        while (line = socket.gets) && line != "\r\n"
          name, value = line.split(":", 2)
          headers[name.strip.downcase] = value.strip
        end
        body = socket.read(headers["content-length"].to_i)
        @requests << [method, path, headers, body]
        status, response_headers, response_body = handler.call(method, path)
        lines = ["HTTP/1.1 #{status} OK", "Content-Length: #{response_body.bytesize}", "Connection: close"]
        response_headers.each { |name, value| lines << "#{name}: #{value}" }
        socket.write("#{lines.join("\r\n")}\r\n\r\n#{response_body}")
        socket.close
      end
    rescue IOError, Errno::EBADF
      nil # The server was closed.
    end
  end

  def setup
    @server = LocalServer.new do |method, path|
      if method == "GET"
        # A redirect must never be followed: it would send the API key to another host.
        [302, { "Location" => "http://attacker.example.com/steal" }, ""]
      elsif path == "/v1/emails"
        [200, { "Content-Type" => "application/json" }, JSON.generate(SENT)]
      else
        [200, { "Content-Type" => "application/json" }, JSON.generate({ "id" => "dom_1", "status" => "verified" })]
      end
    end
    @saved_proxy = ENV.to_h.select { |name, _| name.downcase.end_with?("_proxy") }
    @saved_proxy.each_key { |name| ENV.delete(name) }
    @client = Mailxoft::Client.new(api_key: TEST_KEY, base_url: "http://127.0.0.1:#{@server.port}", max_retries: 0)
  end

  def teardown
    @server.close
    @saved_proxy.each { |name, value| ENV[name] = value }
  end

  def test_sends_headers_and_a_json_body_over_the_wire
    assert_equal SENT, @client.emails.send(from: "Acme <no-reply@example.com>", to: "you@example.com", subject: "Hi",
                                           text: "Hi")
    method, path, headers, body = @server.requests.first
    assert_equal %w[POST /v1/emails], [method, path]
    assert_equal "Bearer #{TEST_KEY}", headers["authorization"]
    assert_equal "application/json", headers["content-type"]
    refute_empty headers["idempotency-key"]
    assert_equal "Acme <no-reply@example.com>", JSON.parse(body)["from"]
  end

  def test_sends_a_post_without_a_body_and_without_a_content_type
    assert_equal "verified", @client.domains.verify("dom_1")["status"]
    method, path, headers, body = @server.requests.first
    assert_equal %w[POST /v1/domains/dom_1/verify], [method, path]
    assert_equal ["0", ""], [headers["content-length"], body.to_s]
    refute headers.key?("content-type")
    assert_equal "Bearer #{TEST_KEY}", headers["authorization"]
  end

  def test_does_not_follow_redirects
    error = assert_raises(Mailxoft::Error) { @client.emails.get("em_1") }
    assert_equal [302, "unexpected_response"], [error.status, error.code]
    assert_equal 1, @server.requests.length
  end
end
