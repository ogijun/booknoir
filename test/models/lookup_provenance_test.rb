require "test_helper"

class LookupProvenanceTest < ActiveSupport::TestCase
  test "uses a bounded summary when the external payload is too large" do
    fields = BookCandidate.members.index_with(nil).merge(
      isbn13: "9784101010014", source: "openbd", title: "吾輩は猫である",
      payload: { "text" => "猫" * 50_000 }
    )
    token = LookupProvenance.sign(BookCandidate.new(**fields))
    payload = LookupProvenance.verify(token).fetch(:payload)
    assert_equal true, payload.fetch("truncated")
    assert_equal "吾輩は猫である", payload.fetch("title")
    assert_operator token.bytesize, :<, 4096
  end
end
