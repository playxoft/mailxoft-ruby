# frozen_string_literal: true

module Mailxoft
  # Sends API calls with Net::HTTP, and retries them when that is safe.
  # api_key and base_url are already checked and normalized (see Config).
  class HttpClient
    DEFAULT_TIMEOUT = 30
    DEFAULT_MAX_RETRIES = 2
    # A Retry-After longer than this (for example a daily quota) is not waited for.
    MAX_RETRY_AFTER_SECONDS = 60
    BASE_DELAY = 0.5
    MAX_DELAY = 8.0
    # How many times a keyed request is tried again while the server says the same key
    # is "still running" (about a minute of waiting in all). See #request.
    MAX_STILL_RUNNING_RETRIES = 10

    REQUEST_CLASSES = {
      "GET" => Net::HTTP::Get,
      "POST" => Net::HTTP::Post,
      "PATCH" => Net::HTTP::Patch,
      "DELETE" => Net::HTTP::Delete
    }.freeze

    # Errors that mean the request did not get an answer. Timeouts are handled first.
    NETWORK_ERRORS = [
      SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError, Net::ProtocolError, Net::HTTPBadResponse
    ].freeze

    NOT_JSON = Object.new.freeze

    # A random key, so the SDK's own retries of a send never send twice.
    def self.new_idempotency_key
      SecureRandom.uuid
    end

    def initialize(api_key:, base_url:, timeout:, max_retries:)
      @api_key = api_key
      @base_url = base_url
      @timeout = timeout
      @max_retries = max_retries
    end

    attr_reader :base_url

    # Never shows the API key.
    def inspect
      "#<#{self.class.name} base_url=#{@base_url.inspect}>"
    end

    # Sends one API call and retries it when that is safe (see #retry_delay).
    #
    # safe_to_retry marks a POST that changes nothing on the server.
    #
    # after_lost_answer is called when the call is about to fail after an earlier try got
    # no answer (timeout or network error), so that try may have done the work. It returns
    # the result to use instead of the error, or nil to raise it.
    #
    # A keyed request whose answer was lost may still be running on the server, which then
    # answers a retry with 409 idempotency_conflict ("still running"). That retry is tried
    # again with backoff, up to MAX_STILL_RUNNING_RETRIES times on top of max_retries,
    # until the server returns the stored answer of the first try.
    def request(method, path, query: nil, body: nil, idempotency_key: nil, safe_to_retry: false, after_lost_answer: nil)
      uri = build_uri(path, query)
      # No Authorization here: #perform sets it on the request itself (see there).
      headers = {
        "Accept" => "application/json",
        "User-Agent" => "mailxoft-ruby/#{VERSION}"
      }
      data = nil
      unless body.nil?
        headers["Content-Type"] = "application/json"
        data = JSON.generate(json_value(body))
      end
      headers["Idempotency-Key"] = idempotency_key if idempotency_key

      # A POST without an idempotency key might run twice, so it is only sent once.
      retries_allowed = method != "POST" || !idempotency_key.nil? || safe_to_retry
      retries = 0
      still_running_retries = 0
      # True once a try got no answer: the server may have done the work anyway.
      lost_answer = false

      loop do
        begin
          return attempt(method, uri, headers, data)
        rescue Error => e
          lost_answer = true if e.status.zero?

          delay = nil
          if lost_answer && idempotency_key && still_running?(e)
            if still_running_retries < MAX_STILL_RUNNING_RETRIES
              delay = backoff_delay(still_running_retries)
              still_running_retries += 1
            end
          elsif retries_allowed && retries < @max_retries
            delay = retry_delay(e, retries)
            retries += 1
          end
          if delay
            pause(delay)
            next
          end

          if lost_answer && after_lost_answer
            recovered = after_lost_answer.call(e)
            return recovered unless recovered.nil?
          end
          raise e
        end
      end
    end

    # Retry-After in seconds: a number of seconds or an HTTP date.
    def self.parse_retry_after(value)
      return nil if value.nil? || value.strip.empty?

      seconds = begin
        Float(value)
      rescue ArgumentError
        nil
      end
      if seconds
        return nil if seconds.nan? || seconds.infinite? || seconds.negative?

        return seconds == seconds.floor ? seconds.to_i : seconds
      end
      begin
        [0, (Time.httpdate(value.strip) - Time.now).ceil].max
      rescue ArgumentError
        nil
      end
    end

    private

    def build_uri(path, query)
      pairs = (query || {}).reject { |_, value| value.nil? }.map { |name, value| [name.to_s, query_value(value)] }
      url = "#{@base_url}/v1#{path}"
      url += "?#{URI.encode_www_form(pairs)}" unless pairs.empty?
      URI(url)
    end

    # Query values as the API takes them: booleans as "true" or "false", times as ISO 8601.
    def query_value(value)
      value.respond_to?(:iso8601) ? value.iso8601 : value.to_s
    end

    # Hash keys as strings, and Time, DateTime and Date values as ISO 8601 text.
    def json_value(value)
      case value
      when Hash then value.each_with_object({}) { |(key, item), out| out[key.to_s] = json_value(item) }
      when Array then value.map { |item| json_value(item) }
      when Time, Date then value.iso8601
      else value
      end
    end

    # One HTTP call. Returns the parsed JSON or raises a Mailxoft::Error.
    def attempt(method, uri, headers, data)
      response = perform(method, uri, headers, data)
      status = response.code.to_i
      text = response.body.to_s.dup.force_encoding(Encoding::UTF_8)
      parsed = parse_json(text)
      if status >= 200 && status < 300
        return nil if text.empty?
        raise unexpected(status, response) if parsed.equal?(NOT_JSON)

        return parsed
      end
      raise error_from_response(status, response, parsed)
    end

    def perform(method, uri, headers, data)
      request = new_request(method, uri, data)
      headers.each { |name, value| request[name] = value }
      # Set on the request, never kept in a hash or a variable, so error trackers that
      # record local variables do not see the key. The request's inspect does not show it.
      request["Authorization"] = "Bearer #{@api_key}"
      connection(uri).request(request)
    rescue Timeout::Error
      raise Error.new("No answer from Mailxoft within #{@timeout} seconds.", status: 0, code: "timeout")
    rescue *NETWORK_ERRORS => e
      raise Error.new("Could not reach Mailxoft: #{e.message}", status: 0, code: "network_error")
    end

    def new_request(method, uri, data)
      if data.nil? && method == "POST"
        # Net::HTTP::Post gives an empty body a form Content-Type. Send no body and no
        # Content-Type instead, like the other Mailxoft SDKs.
        request = Net::HTTPGenericRequest.new("POST", false, true, uri)
        request["Content-Length"] = "0"
        return request
      end
      request = REQUEST_CLASSES.fetch(method).new(uri)
      request.body = data if data
      request
    end

    # A new connection per call. Net::HTTP does not follow redirects, so the API key
    # never goes to another host.
    def connection(uri)
      http = net_http(uri)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = @timeout
      http.read_timeout = @timeout
      http.write_timeout = @timeout
      http
    end

    def net_http(uri)
      Net::HTTP.new(uri.host, uri.port)
    end

    def pause(seconds)
      sleep(seconds)
    end

    def jitter
      rand
    end

    def parse_json(text)
      return NOT_JSON if text.empty?

      JSON.parse(text)
    rescue JSON::ParserError, EncodingError
      NOT_JSON
    end

    def request_id(response)
      response["x-request-id"] || response["cf-ray"]
    end

    def unexpected(status, response)
      Error.new(
        "Unexpected answer from Mailxoft (HTTP #{status}).",
        status: status,
        code: "unexpected_response",
        request_id: request_id(response),
        retry_after: self.class.parse_retry_after(response["retry-after"])
      )
    end

    def error_body?(value)
      value.is_a?(Hash) && value["error"].is_a?(Hash) &&
        value["error"]["code"].is_a?(String) && value["error"]["message"].is_a?(String)
    end

    def error_from_response(status, response, parsed)
      return unexpected(status, response) unless error_body?(parsed)

      error = parsed["error"]
      # A newer server may send a code this SDK version does not list yet; it is passed through as is.
      Error.new(
        error["message"],
        status: status,
        code: error["code"],
        docs: error["docs"].is_a?(String) ? error["docs"] : "",
        details: error["details"],
        request_id: request_id(response),
        retry_after: self.class.parse_retry_after(response["retry-after"])
      )
    end

    # The server's answer to a repeat of a keyed request that has not finished yet.
    def still_running?(error)
      error.code == "idempotency_conflict" && error.details.is_a?(Hash) && error.details["reason"] == "in_progress"
    end

    # Seconds to wait before the next try, or nil when the error should not be retried.
    # Retries 429, 5xx, network errors and timeouts.
    def retry_delay(error, attempt)
      retryable = error.status.zero? || error.status == 429 || error.status >= 500
      return nil unless retryable

      if error.retry_after
        return nil if error.retry_after > MAX_RETRY_AFTER_SECONDS

        # A little jitter so many clients told to wait the same time do not all come back at once.
        return error.retry_after + jitter * 0.25
      end
      backoff_delay(attempt)
    end

    # Exponential backoff (0.5 s, 1 s, 2 s, ... up to 8 s), with jitter between half and the full wait.
    def backoff_delay(attempt)
      backoff = [MAX_DELAY, BASE_DELAY * (2**attempt)].min
      backoff / 2 + jitter * (backoff / 2)
    end
  end
end
