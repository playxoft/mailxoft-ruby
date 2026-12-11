# frozen_string_literal: true

require "date"
require "json"
require "net/http"
require "openssl"
require "securerandom"
require "time"
require "uri"

require_relative "mailxoft/version"
require_relative "mailxoft/config"
require_relative "mailxoft/errors"
require_relative "mailxoft/http_client"
require_relative "mailxoft/webhook"
require_relative "mailxoft/resources/base"
require_relative "mailxoft/resources/emails"
require_relative "mailxoft/resources/sending"
require_relative "mailxoft/resources/domains"
require_relative "mailxoft/resources/templates"
require_relative "mailxoft/resources/audiences"
require_relative "mailxoft/resources/contacts"
require_relative "mailxoft/resources/broadcasts"
require_relative "mailxoft/resources/suppressions"
require_relative "mailxoft/resources/inbound"
require_relative "mailxoft/resources/webhooks"
require_relative "mailxoft/client"

# The Ruby SDK for the Mailxoft email API.
module Mailxoft
  # Checks a webhook's Mailxoft-Signature header against the raw body and returns the event.
  # Needs no API key. See Mailxoft::Webhook.verify.
  def self.verify_webhook(raw_body, headers, secret, tolerance: Webhook::DEFAULT_TOLERANCE)
    Webhook.verify(raw_body, headers, secret, tolerance: tolerance)
  end
end
