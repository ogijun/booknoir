require "test_helper"
require "webmock/minitest"

class RegistrationTest < ActionDispatch::IntegrationTest
  test "catalog requires login" do
    get "/books"
    assert_redirected_to "/session/new"
  end

  test "lookup miss shows an empty form with a normalized ISBN" do
    sign_in
    stub_request(:get, "https://api.openbd.jp/v1/get?isbn=9784101010014").to_return(body: "[null]")
    stub_request(:get, "https://ndlsearch.ndl.go.jp/api/opensearch?isbn=9784101010014").to_return(status: 503)

    post lookups_path, params: { isbn: "4101010013" }
    assert_response :success
    assert_select 'input[name="book[isbn13]"][value="9784101010014"]'
    assert_select 'input[name="book[title]"]:not([value])'
  end

  test "invalid ISBN returns to input and existing ISBN redirects without querying providers" do
    sign_in
    post lookups_path, params: { isbn: "bad" }
    assert_response :unprocessable_content
    assert_select '[role="alert"]', text: /有効な ISBN/

    book = Book.create!(isbn13: "9784101010014", title: "吾輩は猫である")
    post lookups_path, params: { isbn: "978-4-10-101001-4" }
    assert_redirected_to book_path(book)
  end

  test "manual registration saves one source and reuses authors" do
    sign_in
    Author.create!(name: "夏目漱石")

    assert_difference "Book.count", 1 do
      assert_no_difference "Author.count" do
        post "/books", params: { book: { isbn13: "9784101010014", title: "坊っちゃん" }, authors: "夏目漱石" }
      end
    end
    book = Book.find_by!(isbn13: "9784101010014")
    assert_redirected_to book_path(book)
    assert_equal [ "manual" ], book.source_records.pluck(:source)
    assert_equal [ "夏目漱石" ], book.authors.pluck(:name)
  end

  test "invalid provenance cannot create a book" do
    sign_in
    assert_no_difference "Book.count" do
      post "/books", params: { book: { isbn13: "9784101010014", title: "坊っちゃん" }, provenance: "invalid" }
    end
    assert_response :unprocessable_content
  end
  private

  def sign_in
    user = User.create!(email_address: "reader@example.test", password: "test-password")
    post "/session", params: { email_address: user.email_address, password: "test-password" }
  end
end
