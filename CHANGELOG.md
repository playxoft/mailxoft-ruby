# Changelog

All notable changes to the `mailxoft` gem. The version follows [semantic versioning](https://semver.org).

## 0.1.0 (not published yet)

The first release.

- `Mailxoft::Client.new` reads the API key from `MAILXOFT_API_KEY` and the host from `MAILXOFT_API_URL`, else uses the hosted Mailxoft at `https://mail.playxoft.com`. Clear errors when the key is missing or does not start with `mx_live_` or `mx_test_`; the key is never put in a message or in `inspect`.
- The base URL must use `https://`. Plain `http://` only works for `localhost`, `127.0.0.1` and `[::1]`, so a typo never sends the key unencrypted.
- Every API operation: emails (send, batch, schedule, list, get, reschedule, cancel, opens and clicks), OTP codes, magic links, address validation, analytics, domains, templates, audiences, contacts, broadcasts, webhook endpoints, suppressions and inbound email.
- Pass fields as keyword arguments or as a hash.
- `list_all` on every list walks every page, with a block or as an `Enumerator`.
- `Mailxoft.verify_webhook` checks the `Mailxoft-Signature` header of a webhook and returns the event.
- `Mailxoft::Error` with `status`, `code`, `message`, `docs`, `details`, `request_id` and `retry_after`.
- Retries with backoff for 429, 5xx, network errors and timeouts, and an `Idempotency-Key` on every send so retries never send twice.
- Standard library only, Ruby 2.6 and newer.
