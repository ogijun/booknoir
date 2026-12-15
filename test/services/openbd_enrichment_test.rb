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

  [ :timeout, :bad_status, :wrong_count, :oversized ].each do |failure|
    test "splits the batch after #{failure}" do
      first, second = imported_pair
      batch = stub_request(:get, endpoint(first.isbn13, second.isbn13))
      case failure
      when :timeout then batch.to_timeout
      when :bad_status then batch.to_return(status: 400)
      when :wrong_count then batch.to_return(body: "[null]")
      when :oversized then batch.to_return(body: "x" * (BibliographicHttp::MAX_BODY_BYTES + 1))
      end
      stub_request(:get, endpoint(first.isbn13)).to_return(body: [ fixture_record ].to_json)
      stub_request(:get, endpoint(second.isbn13)).to_return(body: "[null]")

      assert_equal({ enriched: 1, unchanged: 1, failed: 0 }, OpenbdEnrichment.call(interval: 0))
      assert_requested batch, times: 1
    end
  end

  test "retries transient statuses before splitting" do
    first, second = imported_pair
    batch = stub_request(:get, endpoint(first.isbn13, second.isbn13))
      .to_return({ status: 429 }, { status: 503 }, { body: [ fixture_record, nil ].to_json })
    assert_equal({ enriched: 1, unchanged: 1, failed: 0 }, OpenbdEnrichment.call(interval: 0))
    assert_requested batch, times: 3
  end

  test "does not retry a single ISBN indefinitely" do
    first, second = imported_pair
    stub_request(:get, endpoint(first.isbn13, second.isbn13)).to_return(body: "[null]")
    failing = stub_request(:get, endpoint(first.isbn13)).to_return(status: 503)
    stub_request(:get, endpoint(second.isbn13)).to_return(body: "[null]")

    assert_equal({ enriched: 0, unchanged: 1, failed: 1 }, OpenbdEnrichment.call(interval: 0))
    assert_requested failing, times: 3
  end

  test "retains an existing openBD source while filling only blank fields" do
    first, second = imported_pair
    first.update!(publisher: "手入力出版社")
    first.source_records.create!(source: :openbd, attribution: "元の出典")
    stub_request(:get, endpoint(first.isbn13, second.isbn13)).to_return(body: [ fixture_record, nil ].to_json)
    assert_equal({ enriched: 1, unchanged: 1, failed: 0 }, OpenbdEnrichment.call(interval: 0))
    assert_equal "手入力出版社", first.reload.publisher
    assert_equal "元の出典", first.source_records.openbd.sole.attribution
    assert first.authors.any?
  end

  test "isolates a persistence failure and still fills the next book" do
    first, second = imported_pair
    second_record = fixture_record
    second_record["summary"]["isbn"] = second.isbn13
    stub_request(:get, endpoint(first.isbn13, second.isbn13))
      .to_return(body: [ fixture_record, second_record ].to_json)
    Book.connection.execute(<<~SQL)
      CREATE TEMP TRIGGER reject_enrichment BEFORE UPDATE ON books
      WHEN old.id = #{first.id} BEGIN SELECT RAISE(ABORT, 'test rejection'); END
    SQL

    assert_equal({ enriched: 1, unchanged: 0, failed: 1 }, OpenbdEnrichment.call(interval: 0))
    assert_nil first.reload.publisher
    assert second.reload.publisher.present?
  ensure
    Book.connection.execute("DROP TRIGGER IF EXISTS reject_enrichment")
  end

  private

  def imported_pair
    %w[9784101010014 9784088820958].map do |isbn|
      book = Book.create!(isbn13: isbn, title: "取り込み本")
      book.source_records.create!(source: :delicious_library, attribution: "取り込み")
      book
    end
  end

  def endpoint(*isbns)
    "https://api.openbd.jp/v1/get?#{URI.encode_www_form(isbn: isbns.join(","))}"
  end

  def fixture_record
    JSON.parse(file_fixture("openbd.json").read).first
  end
end
