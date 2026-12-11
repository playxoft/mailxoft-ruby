# frozen_string_literal: true

require_relative "lib/mailxoft/version"

Gem::Specification.new do |spec|
  spec.name = "mailxoft"
  spec.version = Mailxoft::VERSION
  spec.authors = ["Playxoft"]
  spec.summary = "Ruby SDK for the Mailxoft email API."
  spec.description = "A zero-dependency client for the Mailxoft email API: send email, one-time codes and " \
                     "magic links, manage domains, templates, contacts, broadcasts and inbound email, " \
                     "and verify webhooks."
  spec.homepage = "https://github.com/playxoft/mailxoft-ruby"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 2.6"

  spec.metadata = {
    "homepage_uri" => "https://github.com/playxoft/mailxoft-ruby",
    "documentation_uri" => "https://mail.playxoft.com/docs",
    "source_code_uri" => "https://github.com/playxoft/mailxoft-ruby",
    "changelog_uri" => "https://github.com/playxoft/mailxoft-ruby/blob/main/CHANGELOG.md",
    "bug_tracker_uri" => "https://github.com/playxoft/mailxoft-ruby/issues"
  }

  spec.files = Dir["lib/**/*.rb"] + %w[README.md CHANGELOG.md LICENSE]
  spec.require_paths = ["lib"]
end
