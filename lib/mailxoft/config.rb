# frozen_string_literal: true

module Mailxoft
  # The hosted Mailxoft. Self-hosters pass base_url or set MAILXOFT_API_URL.
  # If the product domain changes, this is the one line to update.
  DEFAULT_BASE_URL = "https://mail.playxoft.com"

  API_KEY_ENV = "MAILXOFT_API_KEY"
  API_URL_ENV = "MAILXOFT_API_URL"

  # Where the client gets its API key and base URL: the arguments, then the environment, then defaults.
  module Config
    KEY_PREFIXES = %w[mx_live_ mx_test_].freeze

    # The only hosts a base URL may reach over plain http (local development).
    LOCAL_HOSTS = %w[localhost 127.0.0.1 ::1].freeze

    PLAIN_HTTP = "Mailxoft: the base URL must start with https://, so your API key is never sent unencrypted. " \
                 "Plain http:// is only allowed for localhost, 127.0.0.1 and [::1]."

    MISSING_KEY = "Mailxoft: no API key. Set the MAILXOFT_API_KEY environment variable, or pass it: " \
                  'Mailxoft::Client.new(api_key: "mx_live_..."). ' \
                  "Create a key in the Mailxoft dashboard, under API keys."

    module_function

    # An environment variable, or nil when it is missing or empty.
    def read_env(name)
      value = ENV.fetch(name, "").strip
      value.empty? ? nil : value
    end

    # The given key, else MAILXOFT_API_KEY. Raises ArgumentError when it is missing or looks wrong.
    def resolve_api_key(given)
      key = given.to_s.strip
      key = read_env(API_KEY_ENV).to_s if key.empty?
      raise ArgumentError, MISSING_KEY if key.empty?

      problem = key_problem(key)
      raise ArgumentError, problem if problem

      key
    end

    # Why key cannot be a Mailxoft API key, or nil when it looks fine. Never includes the key.
    def key_problem(key)
      return nil if key.start_with?(*KEY_PREFIXES)

      hint =
        if key.match?(/\Abearer\s/i)
          ' Leave out "Bearer ": pass only the key.'
        elsif key.start_with?("whsec_")
          " This looks like a webhook signing secret, not an API key."
        elsif key.start_with?('"', "'")
          " Remove the quotes around it."
        else
          ""
        end
      "Mailxoft: the API key does not look right. Keys start with mx_live_ or mx_test_.#{hint}"
    end

    # The given URL, else MAILXOFT_API_URL, else the hosted Mailxoft.
    # Accepts "https://host", "https://host/" and "https://host/v1"; returns "https://host".
    # Plain http is only accepted for localhost, so a typo never sends the key unencrypted.
    def resolve_base_url(given)
      value = given.to_s.strip
      value = read_env(API_URL_ENV) || DEFAULT_BASE_URL if value.empty?
      uri = parse_url(value)
      raise ArgumentError, bad_url(value) unless uri
      raise ArgumentError, PLAIN_HTTP if uri.scheme.downcase == "http" && !LOCAL_HOSTS.include?(uri.hostname.downcase)

      value.sub(%r{/+\z}, "").sub(%r{/v1\z}, "")
    end

    # The URL when it is a full http or https URL, else nil.
    def parse_url(value)
      uri = URI.parse(value)
      return nil unless %w[http https].include?(uri.scheme.to_s.downcase) && !uri.hostname.to_s.empty?

      uri
    rescue URI::InvalidURIError
      nil
    end

    # Why the base URL is refused. Never includes the value: it could be a key put in the wrong variable.
    def bad_url(value)
      hint = ""
      if value.start_with?(*KEY_PREFIXES)
        hint = " It looks like an API key: check that MAILXOFT_API_KEY and MAILXOFT_API_URL are not swapped."
      end
      "Mailxoft: the base URL (base_url or MAILXOFT_API_URL) is not a full URL. " \
        "Use one like https://mail.example.com.#{hint}"
    end
  end
end
