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
    candidate = BookLookup.call(ISBN)
    assert_equal "ndl", candidate.source
    assert_equal "吾輩は猫である", candidate.title
    assert_equal [ "夏目漱石" ], candidate.authors
    assert_equal 610, candidate.pages
    assert_equal "2003.6", candidate.published_text
    assert_nil candidate.published_on
  end

  test "openBD keeps usable summary with missing and array shaped ONIX" do
    %w[openbd_no_onix.json openbd_array_onix.json].each do |name|
      stub_request(:get, OPENBD).to_return(body: file_fixture(name).read)
      candidate = Openbd.lookup(ISBN)
      assert_equal "吾輩は猫である", candidate.title
      assert_equal [ "夏目漱石" ], candidate.authors
    end
  end

  test "openBD extracts subtitle content and author reading" do
    stub_request(:get, OPENBD).to_return(body: file_fixture("openbd_subtitle.json").read)
    candidate = Openbd.lookup(ISBN)
    assert_equal "副題", candidate.subtitle
    assert_equal({ "夏目漱石" => "ナツメソウセキ" }, candidate.author_readings)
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
