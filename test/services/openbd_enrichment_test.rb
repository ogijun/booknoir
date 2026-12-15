require "test_helper"
require "webmock/minitest"

class OpenbdEnrichmentTest < ActiveSupport::TestCase
  test "enriches imported books in a batch without overwriting existing values" do
    first = Book.create!(isbn13: "9784101010014", title: "訂正済み", memo: "手入力")
    second = Book.create!(isbn13: "9784088820958", title: "漫画", publisher: "手入力社")
    [ first, second ].each { |book| book.source_records.create!(source: :delicious_library, attribution: "取り込み") }
    record = JSON.parse(file_fixture("openbd.json").read).first
    url = "https://api.openbd.jp/v1/get?isbn=9784101010014%2C9784088820958"
    request = stub_request(:get, url).to_return(body: [ record, nil ].to_json)

    assert_equal({ enriched: 1, unchanged: 1, failed: 0 }, OpenbdEnrichment.call(interval: 0))
    assert_equal "訂正済み", first.reload.title
    assert_equal "手入力", first.memo
    assert_equal record.dig("summary", "publisher"), first.publisher
    assert_equal [ "openbd" ], first.source_records.where(source: :openbd).pluck(:source)
    assert_equal "手入力社", second.reload.publisher
    assert_requested request, times: 1
    assert_no_difference "SourceRecord.count" do
      OpenbdEnrichment.call(interval: 0)
    end
  end
end
