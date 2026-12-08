require "test_helper"
require "webmock/minitest"

class BibliographicHttpTest < ActiveSupport::TestCase
  URL = "https://api.openbd.jp/v1/get?isbn=9784101010014"

  test "discards oversized bodies even without a content length" do
    stub_request(:get, URL).to_return(body: "a" * (1024 * 1024 + 1))
    assert_nil BibliographicHttp.get(URL)
  end

  test "bounds the whole exchange including a slow body" do
    stub_request(:get, URL).to_return do
      sleep 0.15
      { body: "finished" }
    end

    assert_nil BibliographicHttp.get(URL, timeout: 0.03)
  end
end
