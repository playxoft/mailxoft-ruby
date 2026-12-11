# frozen_string_literal: true

require "test_helper"

# One call per API operation: every operation of /v1/openapi.json, with its method, path, query and body.
class ResourcesTest < MailxoftTest
  # The 70 operations of https://mail.playxoft.com/v1/openapi.json.
  OPENAPI_OPERATIONS = [
    "POST /v1/emails", "GET /v1/emails", "POST /v1/emails/batch", "GET /v1/emails/{id}",
    "DELETE /v1/emails/{id}", "PATCH /v1/emails/{id}", "GET /v1/emails/{id}/opens", "GET /v1/emails/{id}/clicks",
    "POST /v1/otp/send", "POST /v1/otp/verify", "POST /v1/magic-links/send", "POST /v1/magic-links/verify",
    "POST /v1/validate", "GET /v1/analytics",
    "GET /v1/domains", "POST /v1/domains", "GET /v1/domains/{id}", "DELETE /v1/domains/{id}",
    "POST /v1/domains/{id}/verify", "POST /v1/domains/{id}/auto-dns",
    "GET /v1/templates", "POST /v1/templates", "GET /v1/templates/{id}", "PATCH /v1/templates/{id}",
    "DELETE /v1/templates/{id}", "POST /v1/templates/{id}/render",
    "GET /v1/audiences", "POST /v1/audiences", "GET /v1/audiences/{id}", "PATCH /v1/audiences/{id}",
    "DELETE /v1/audiences/{id}", "POST /v1/audiences/{id}/contacts", "DELETE /v1/audiences/{id}/contacts/{contact_id}",
    "GET /v1/contacts", "POST /v1/contacts", "POST /v1/contacts/bulk", "GET /v1/contacts/{id}",
    "PATCH /v1/contacts/{id}", "DELETE /v1/contacts/{id}", "POST /v1/contacts/{id}/unsubscribe",
    "POST /v1/contacts/{id}/resubscribe",
    "GET /v1/broadcasts", "POST /v1/broadcasts", "GET /v1/broadcasts/{id}", "PATCH /v1/broadcasts/{id}",
    "DELETE /v1/broadcasts/{id}", "POST /v1/broadcasts/{id}/send", "POST /v1/broadcasts/{id}/cancel",
    "GET /v1/webhooks", "POST /v1/webhooks", "GET /v1/webhooks/{id}", "PATCH /v1/webhooks/{id}",
    "DELETE /v1/webhooks/{id}", "POST /v1/webhooks/{id}/rotate-secret", "POST /v1/webhooks/{id}/test",
    "GET /v1/webhooks/{id}/deliveries", "GET /v1/webhooks/{id}/deliveries/{delivery_id}",
    "POST /v1/webhooks/{id}/deliveries/{delivery_id}/retry",
    "GET /v1/suppressions", "POST /v1/suppressions", "GET /v1/suppressions/{id}", "DELETE /v1/suppressions/{id}",
    "GET /v1/inbound/addresses", "POST /v1/inbound/addresses", "GET /v1/inbound/addresses/{id}",
    "PATCH /v1/inbound/addresses/{id}", "DELETE /v1/inbound/addresses/{id}",
    "GET /v1/inbound/emails", "GET /v1/inbound/emails/{id}", "POST /v1/inbound/emails/{id}/read"
  ].freeze

  FROM = "Acme <no-reply@example.com>"
  CHRISTMAS = Time.utc(2026, 12, 24, 9, 0, 0)

  # [operation, call, path, query, body]. A body of nil means no body is sent.
  CASES = [
    # Emails
    ["POST /v1/emails", ->(c) { c.emails.send(EMAIL) }, "/v1/emails", {}, EMAIL],
    ["GET /v1/emails", ->(c) { c.emails.list(status: "sent") }, "/v1/emails", { "status" => "sent" }, nil],
    ["POST /v1/emails/batch", ->(c) { c.emails.batch([EMAIL, EMAIL]) }, "/v1/emails/batch", {}, [EMAIL, EMAIL]],
    ["GET /v1/emails/{id}", ->(c) { c.emails.get("em_1") }, "/v1/emails/em_1", {}, nil],
    ["DELETE /v1/emails/{id}", ->(c) { c.emails.cancel("em_1") }, "/v1/emails/em_1", {}, nil],
    ["PATCH /v1/emails/{id}", ->(c) { c.emails.reschedule("em_1", CHRISTMAS) }, "/v1/emails/em_1", {},
     { "scheduled_at" => "2026-12-24T09:00:00Z" }],
    ["GET /v1/emails/{id}/opens", ->(c) { c.emails.opens("em_1", limit: 10) }, "/v1/emails/em_1/opens",
     { "limit" => "10" }, nil],
    ["GET /v1/emails/{id}/clicks", ->(c) { c.emails.clicks("em_1") }, "/v1/emails/em_1/clicks", {}, nil],
    # OTP, magic links, validation, analytics
    ["POST /v1/otp/send", ->(c) { c.otp.send(email: "you@example.com", purpose: "login", from: FROM) },
     "/v1/otp/send", {}, { "email" => "you@example.com", "purpose" => "login", "from" => FROM }],
    ["POST /v1/otp/verify", ->(c) { c.otp.verify(email: "you@example.com", purpose: "login", code: "482913") },
     "/v1/otp/verify", {}, { "email" => "you@example.com", "purpose" => "login", "code" => "482913" }],
    ["POST /v1/magic-links/send",
     lambda { |c|
       c.magic_links.send(email: "you@example.com", purpose: "login", redirect_url: "https://example.com/cb", from: FROM)
     },
     "/v1/magic-links/send", {},
     { "email" => "you@example.com", "purpose" => "login", "redirect_url" => "https://example.com/cb", "from" => FROM }],
    ["POST /v1/magic-links/verify", ->(c) { c.magic_links.verify(token: "tok", purpose: "login") },
     "/v1/magic-links/verify", {}, { "token" => "tok", "purpose" => "login" }],
    ["POST /v1/validate", ->(c) { c.validate("you@example.com") }, "/v1/validate", {}, { "email" => "you@example.com" }],
    ["GET /v1/analytics", ->(c) { c.analytics.get(from: "2026-12-01", to: "2026-12-07", group_by: "day") },
     "/v1/analytics", { "from" => "2026-12-01", "to" => "2026-12-07", "group_by" => "day" }, nil],
    # Domains
    ["GET /v1/domains", ->(c) { c.domains.list }, "/v1/domains", {}, nil],
    ["POST /v1/domains", ->(c) { c.domains.create(name: "example.com") }, "/v1/domains", {},
     { "name" => "example.com" }],
    ["GET /v1/domains/{id}", ->(c) { c.domains.get("dom_1") }, "/v1/domains/dom_1", {}, nil],
    ["DELETE /v1/domains/{id}", ->(c) { c.domains.delete("dom_1") }, "/v1/domains/dom_1", {}, nil],
    ["POST /v1/domains/{id}/verify", ->(c) { c.domains.verify("dom_1") }, "/v1/domains/dom_1/verify", {}, nil],
    ["POST /v1/domains/{id}/auto-dns", ->(c) { c.domains.auto_dns("dom_1") }, "/v1/domains/dom_1/auto-dns", {}, nil],
    # Templates
    ["GET /v1/templates", ->(c) { c.templates.list(limit: 5) }, "/v1/templates", { "limit" => "5" }, nil],
    ["POST /v1/templates", ->(c) { c.templates.create(name: "Welcome", subject: "Hi {{name}}", html: "<p>Hi</p>") },
     "/v1/templates", {}, { "name" => "Welcome", "subject" => "Hi {{name}}", "html" => "<p>Hi</p>" }],
    ["GET /v1/templates/{id}", ->(c) { c.templates.get("welcome") }, "/v1/templates/welcome", {}, nil],
    ["PATCH /v1/templates/{id}", ->(c) { c.templates.update("welcome", subject: "Hello", base_version: 2) },
     "/v1/templates/welcome", {}, { "subject" => "Hello", "base_version" => 2 }],
    ["DELETE /v1/templates/{id}", ->(c) { c.templates.delete("welcome") }, "/v1/templates/welcome", {}, nil],
    ["POST /v1/templates/{id}/render", ->(c) { c.templates.render("welcome", variables: { name: "Ada" }) },
     "/v1/templates/welcome/render", {}, { "variables" => { "name" => "Ada" } }],
    # Audiences
    ["GET /v1/audiences", ->(c) { c.audiences.list }, "/v1/audiences", {}, nil],
    ["POST /v1/audiences", ->(c) { c.audiences.create(name: "Newsletter") }, "/v1/audiences", {},
     { "name" => "Newsletter" }],
    ["GET /v1/audiences/{id}", ->(c) { c.audiences.get("aud_1") }, "/v1/audiences/aud_1", {}, nil],
    ["PATCH /v1/audiences/{id}", ->(c) { c.audiences.update("aud_1", name: "News") }, "/v1/audiences/aud_1", {},
     { "name" => "News" }],
    ["DELETE /v1/audiences/{id}", ->(c) { c.audiences.delete("aud_1") }, "/v1/audiences/aud_1", {}, nil],
    ["POST /v1/audiences/{id}/contacts", ->(c) { c.audiences.add_contacts("aud_1", emails: ["you@example.com"]) },
     "/v1/audiences/aud_1/contacts", {}, { "emails" => ["you@example.com"] }],
    ["DELETE /v1/audiences/{id}/contacts/{contact_id}", ->(c) { c.audiences.remove_contact("aud_1", "you@example.com") },
     "/v1/audiences/aud_1/contacts/you%40example.com", {}, nil],
    # Contacts
    ["GET /v1/contacts", ->(c) { c.contacts.list(status: "subscribed", q: "ada") }, "/v1/contacts",
     { "status" => "subscribed", "q" => "ada" }, nil],
    ["POST /v1/contacts", ->(c) { c.contacts.create(email: "you@example.com", first_name: "Ada") }, "/v1/contacts", {},
     { "email" => "you@example.com", "first_name" => "Ada" }],
    ["POST /v1/contacts/bulk", ->(c) { c.contacts.bulk(contacts: [{ email: "you@example.com" }], on_duplicate: "skip") },
     "/v1/contacts/bulk", {}, { "contacts" => [{ "email" => "you@example.com" }], "on_duplicate" => "skip" }],
    ["GET /v1/contacts/{id}", ->(c) { c.contacts.get("con_1") }, "/v1/contacts/con_1", {}, nil],
    ["PATCH /v1/contacts/{id}", ->(c) { c.contacts.update("con_1", fields: { plan: "pro" }) }, "/v1/contacts/con_1",
     {}, { "fields" => { "plan" => "pro" } }],
    ["DELETE /v1/contacts/{id}", ->(c) { c.contacts.delete("con_1") }, "/v1/contacts/con_1", {}, nil],
    ["POST /v1/contacts/{id}/unsubscribe", ->(c) { c.contacts.unsubscribe("con_1", audience_id: "aud_1") },
     "/v1/contacts/con_1/unsubscribe", {}, { "audience_id" => "aud_1" }],
    ["POST /v1/contacts/{id}/resubscribe", ->(c) { c.contacts.resubscribe("con_1") }, "/v1/contacts/con_1/resubscribe",
     {}, {}],
    # Broadcasts
    ["GET /v1/broadcasts", ->(c) { c.broadcasts.list }, "/v1/broadcasts", {}, nil],
    ["POST /v1/broadcasts", ->(c) { c.broadcasts.create(name: "December news", from: FROM) }, "/v1/broadcasts", {},
     { "name" => "December news", "from" => FROM }],
    ["GET /v1/broadcasts/{id}", ->(c) { c.broadcasts.get("bc_1") }, "/v1/broadcasts/bc_1", {}, nil],
    ["PATCH /v1/broadcasts/{id}", ->(c) { c.broadcasts.update("bc_1", template_id: nil) }, "/v1/broadcasts/bc_1", {},
     { "template_id" => nil }],
    ["DELETE /v1/broadcasts/{id}", ->(c) { c.broadcasts.delete("bc_1") }, "/v1/broadcasts/bc_1", {}, nil],
    ["POST /v1/broadcasts/{id}/send", ->(c) { c.broadcasts.schedule("bc_1", CHRISTMAS) }, "/v1/broadcasts/bc_1/send",
     {}, { "scheduled_at" => "2026-12-24T09:00:00Z" }],
    ["POST /v1/broadcasts/{id}/cancel", ->(c) { c.broadcasts.cancel("bc_1") }, "/v1/broadcasts/bc_1/cancel", {}, nil],
    # Webhook endpoints
    ["GET /v1/webhooks", ->(c) { c.webhooks.list }, "/v1/webhooks", {}, nil],
    ["POST /v1/webhooks", ->(c) { c.webhooks.create(url: "https://example.com/hook", events: ["email.bounced"]) },
     "/v1/webhooks", {}, { "url" => "https://example.com/hook", "events" => ["email.bounced"] }],
    ["GET /v1/webhooks/{id}", ->(c) { c.webhooks.get("whe_1") }, "/v1/webhooks/whe_1", {}, nil],
    ["PATCH /v1/webhooks/{id}", ->(c) { c.webhooks.update("whe_1", enabled: false) }, "/v1/webhooks/whe_1", {},
     { "enabled" => false }],
    ["DELETE /v1/webhooks/{id}", ->(c) { c.webhooks.delete("whe_1") }, "/v1/webhooks/whe_1", {}, nil],
    ["POST /v1/webhooks/{id}/rotate-secret", ->(c) { c.webhooks.rotate_secret("whe_1") },
     "/v1/webhooks/whe_1/rotate-secret", {}, nil],
    ["POST /v1/webhooks/{id}/test", ->(c) { c.webhooks.test("whe_1") }, "/v1/webhooks/whe_1/test", {}, nil],
    ["GET /v1/webhooks/{id}/deliveries", ->(c) { c.webhooks.deliveries("whe_1", status: "failed") },
     "/v1/webhooks/whe_1/deliveries", { "status" => "failed" }, nil],
    ["GET /v1/webhooks/{id}/deliveries/{delivery_id}", ->(c) { c.webhooks.delivery("whe_1", "whd_1") },
     "/v1/webhooks/whe_1/deliveries/whd_1", {}, nil],
    ["POST /v1/webhooks/{id}/deliveries/{delivery_id}/retry", ->(c) { c.webhooks.retry_delivery("whe_1", "whd_1") },
     "/v1/webhooks/whe_1/deliveries/whd_1/retry", {}, nil],
    # Suppressions
    ["GET /v1/suppressions", ->(c) { c.suppressions.list(reason: "manual") }, "/v1/suppressions",
     { "reason" => "manual" }, nil],
    ["POST /v1/suppressions", ->(c) { c.suppressions.add(emails: ["you@example.com"], note: "Asked by phone") },
     "/v1/suppressions", {}, { "emails" => ["you@example.com"], "note" => "Asked by phone" }],
    ["GET /v1/suppressions/{id}", ->(c) { c.suppressions.get("you@example.com") }, "/v1/suppressions/you%40example.com",
     {}, nil],
    ["DELETE /v1/suppressions/{id}", ->(c) { c.suppressions.remove("sup_1") }, "/v1/suppressions/sup_1", {}, nil],
    # Inbound
    ["GET /v1/inbound/addresses", ->(c) { c.inbound.addresses.list }, "/v1/inbound/addresses", {}, nil],
    ["POST /v1/inbound/addresses", ->(c) { c.inbound.addresses.create(address: "support@inbound.example.com") },
     "/v1/inbound/addresses", {}, { "address" => "support@inbound.example.com" }],
    ["GET /v1/inbound/addresses/{id}", ->(c) { c.inbound.addresses.get("ina_1") }, "/v1/inbound/addresses/ina_1", {},
     nil],
    ["PATCH /v1/inbound/addresses/{id}", ->(c) { c.inbound.addresses.update("ina_1", forward_to: nil) },
     "/v1/inbound/addresses/ina_1", {}, { "forward_to" => nil }],
    ["DELETE /v1/inbound/addresses/{id}", ->(c) { c.inbound.addresses.delete("ina_1") }, "/v1/inbound/addresses/ina_1",
     {}, nil],
    ["GET /v1/inbound/emails", ->(c) { c.inbound.emails.list(unread: true) }, "/v1/inbound/emails",
     { "unread" => "true" }, nil],
    ["GET /v1/inbound/emails/{id}", ->(c) { c.inbound.emails.get("inm_1") }, "/v1/inbound/emails/inm_1", {}, nil],
    ["POST /v1/inbound/emails/{id}/read", ->(c) { c.inbound.emails.mark_read("inm_1") },
     "/v1/inbound/emails/inm_1/read", {}, nil]
  ].freeze

  # The calls that always carry an Idempotency-Key header.
  KEYED = ["POST /v1/emails", "POST /v1/emails/batch", "POST /v1/otp/send", "POST /v1/magic-links/send"].freeze

  def test_every_openapi_operation_has_a_call
    assert_equal 70, OPENAPI_OPERATIONS.uniq.length
    assert_equal OPENAPI_OPERATIONS.sort, CASES.map(&:first).sort
  end

  CASES.each do |operation, call, path, query, body|
    define_method("test_#{operation.downcase.gsub(/[^a-z0-9]+/, '_')}") do
      answers(answer(200, { "ok" => true }))
      assert_equal({ "ok" => true }, call.call(client))

      sent = @api.calls.first
      uri = URI(sent.url)
      assert_equal operation.split(" ").first, sent.method
      assert_equal path, uri.path
      assert_equal query, URI.decode_www_form(uri.query.to_s).to_h
      if body.nil?
        assert_nil sent.body
      else
        assert_equal JSON.parse(JSON.generate(body)), sent.body
      end
      assert_equal KEYED.include?(operation), sent.headers.key?("idempotency-key")
    end
  end

  def test_otp_valid_returns_a_boolean
    answers(answer(200, { "valid" => false, "reason" => "expired" }))
    assert_equal false, client.otp.valid?(email: "you@example.com", purpose: "login", code: "1")
  end

  def test_webhooks_verify_is_on_the_client_too
    error = catch_error(Mailxoft::WebhookError) { client.webhooks.verify("{}", {}, "whsec_test") }
    assert_equal "missing_signature", error.code
  end
end
