# frozen_string_literal: true

require "test_helper"

class PaginationTest < MailxoftTest
  def query(call)
    URI.decode_www_form(URI(call.url).query.to_s).to_h
  end

  def test_list_returns_one_page
    page = { "data" => [{ "id" => "con_2" }, { "id" => "con_1" }], "next_cursor" => "con_1" }
    api = answers(answer(200, page))
    assert_equal page, client.contacts.list(limit: 2, audience_id: "aud_1")
    assert_equal({ "limit" => "2", "audience_id" => "aud_1" }, query(api.calls.first))
  end

  def test_list_all_walks_every_page_with_the_same_filters
    api = answers(
      answer(200, { "data" => [{ "id" => "em_3" }, { "id" => "em_2" }], "next_cursor" => "em_2" }),
      answer(200, { "data" => [{ "id" => "em_1" }], "next_cursor" => nil })
    )
    ids = client.emails.list_all(status: "bounced", limit: 2).map { |email| email["id"] }
    assert_equal %w[em_3 em_2 em_1], ids
    assert_equal({ "status" => "bounced", "limit" => "2" }, query(api.calls[0]))
    assert_equal({ "status" => "bounced", "limit" => "2", "cursor" => "em_2" }, query(api.calls[1]))
  end

  def test_list_all_takes_a_block
    answers(answer(200, { "data" => [{ "id" => "dom_2" }, { "id" => "dom_1" }], "next_cursor" => nil }))
    seen = []
    client.domains.list_all { |domain| seen << domain["id"] }
    assert_equal %w[dom_2 dom_1], seen
  end

  def test_list_all_starts_at_the_given_cursor
    api = answers(answer(200, { "data" => [], "next_cursor" => nil }))
    assert_equal [], client.domains.list_all({ "cursor" => "dom_9" }).to_a
    assert_equal({ "cursor" => "dom_9" }, query(api.calls.first))
  end

  def test_list_all_fetches_the_next_page_only_when_needed
    api = answers(answer(200, { "data" => [{ "id" => "sup_2" }, { "id" => "sup_1" }], "next_cursor" => "sup_1" }))
    assert_equal({ "id" => "sup_2" }, client.suppressions.list_all.first)
    assert_equal 1, api.calls.length
  end

  def test_list_all_makes_no_call_until_it_is_iterated
    api = answers
    client.templates.list_all
    assert_empty api.calls
  end
end
