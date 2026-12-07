require "test_helper"
require "webmock/minitest"

class BookLookupTest < ActiveSupport::TestCase
  ISBN = "9784101010014"
  OPENBD = "https://api.openbd.jp/v1/get?isbn=#{ISBN}"
  NDL = "https://ndlsearch.ndl.go.jp/api/opensearch?isbn=#{ISBN}"

  test "openBD supplies the first candidate without writing a book" do
    stub_request(:get, OPENBD).to_return(body: file_fixture("openbd.json").read)
    assert_no_difference "Book.count" do
      candidate = BookLookup.call(ISBN)
      assert_equal "openbd", candidate.source
      assert_match(/吾輩は猫である/, candidate.title)
    end
    assert_not_requested :get, NDL
  end

  test "NDL supplies a candidate when openBD times out" do
    stub_request(:get, OPENBD).to_timeout
    stub_request(:get, NDL).to_return(body: file_fixture("ndl.xml").read)
    assert_equal "ndl", BookLookup.call(ISBN).source
  end

  test "failed responses lead to manual input" do
    stub_request(:get, OPENBD).to_return(body: "invalid JSON")
    stub_request(:get, NDL).to_return(status: 503)
    assert_nil BookLookup.call(ISBN)
  end

  test "an existing book takes precedence over both sources" do
    book = Book.create!(isbn13: ISBN, title: "登録済み")
    assert_equal book, BookLookup.call(ISBN)
    assert_not_requested :get, OPENBD
    assert_not_requested :get, NDL
  end
end
