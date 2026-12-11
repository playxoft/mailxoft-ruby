# frozen_string_literal: true

module Mailxoft
  # A client for the Mailxoft API.
  #
  #   client = Mailxoft::Client.new
  #   client.emails.send(from: "Acme <hello@example.com>", to: ["you@example.com"], subject: "Hi", text: "Hello")
  #
  # Mailxoft::Client.new reads the API key from MAILXOFT_API_KEY and the host from
  # MAILXOFT_API_URL, else it uses the hosted Mailxoft (https://mail.playxoft.com).
  #
  # - api_key: a workspace API key, mx_live_... or mx_test_.... Keep it on the server.
  # - base_url: the Mailxoft host, e.g. https://mail.example.com for a self-hosted instance.
  # - timeout: seconds to wait for each attempt. Default 30.
  # - max_retries: extra tries after a 429, a 5xx, a network error or a timeout. Default 2.
  class Client
    attr_reader :emails, :analytics, :otp, :magic_links, :webhooks,
                :domains, :templates, :audiences, :contacts, :broadcasts, :suppressions, :inbound

    def initialize(api_key: nil, base_url: nil, timeout: HttpClient::DEFAULT_TIMEOUT,
                   max_retries: HttpClient::DEFAULT_MAX_RETRIES)
      @http = HttpClient.new(
        api_key: Config.resolve_api_key(api_key),
        base_url: Config.resolve_base_url(base_url),
        timeout: timeout,
        max_retries: max_retries
      )
      @emails = Resources::Emails.new(@http)
      @analytics = Resources::Analytics.new(@http)
      @otp = Resources::Otp.new(@http)
      @magic_links = Resources::MagicLinks.new(@http)
      # Webhook endpoints, and verify for the events they get.
      @webhooks = Resources::Webhooks.new(@http)
      # Managing the workspace. These need a full access key; a test key can only read.
      @domains = Resources::Domains.new(@http)
      @templates = Resources::Templates.new(@http)
      @audiences = Resources::Audiences.new(@http)
      @contacts = Resources::Contacts.new(@http)
      @broadcasts = Resources::Broadcasts.new(@http)
      @suppressions = Resources::Suppressions.new(@http)
      @inbound = Resources::Inbound.new(@http)
    end

    # The Mailxoft host this client sends to.
    def base_url
      @http.base_url
    end

    # POST /v1/validate: syntax, MX records, disposable and role addresses, suppression list.
    def validate(email)
      # Validation changes nothing on the server, so it is safe to retry.
      @http.request("POST", "/validate", body: { "email" => email }, safe_to_retry: true)
    end

    # Never shows the API key.
    def inspect
      "#<#{self.class.name} base_url=#{base_url.inspect}>"
    end
  end
end
