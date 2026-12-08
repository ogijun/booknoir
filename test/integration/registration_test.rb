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

  test "manual entry normalizes the ISBN without querying either provider" do
    sign_in
    post lookups_path, params: { isbn: "4101010013", manual: "1" }

    assert_response :success
    assert_select 'input[name="book[isbn13]"][value="9784101010014"]'
    assert_select 'input[name="book[title]"]:not([value])'
    assert_not_requested :get, "https://api.openbd.jp/v1/get?isbn=9784101010014"
    assert_not_requested :get, "https://ndlsearch.ndl.go.jp/api/opensearch?isbn=9784101010014"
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

  test "expired, modified and mismatched provenance can be saved manually after review" do
    sign_in
    stub_request(:get, "https://api.openbd.jp/v1/get?isbn=9784101010014")
      .to_return(body: file_fixture("openbd.json").read)
    post lookups_path, params: { isbn: "9784101010014" }
    token = css_select('input[name="provenance"]').first["value"]
    edited = { isbn13: "9784101010014", title: "訂正後" }

    [
      [ edited, token + "modified", 0 ],
      [ edited.merge(isbn13: "9784088820958"), token, 0 ],
      [ edited, token, 2.hours ]
    ].each do |book_params, provenance, elapsed|
      travel elapsed do
        assert_no_difference "Book.count" do
          post books_path, params: { book: book_params, provenance: provenance }
        end
        assert_response :unprocessable_content
        assert_select 'input[name="provenance"]', count: 0
        assert_select "p", text: /出典 手入力/
        assert_select 'input[name="book[title]"][value="訂正後"]'
      end
    end

    post books_path, params: { book: edited }
    assert_equal "manual", Book.last.source_records.sole.source
  end

  test "validation failure retains signed attribution and imports the reading" do
    sign_in
    stub_request(:get, "https://api.openbd.jp/v1/get?isbn=9784101010014")
      .to_return(body: file_fixture("openbd_subtitle.json").read)
    post lookups_path, params: { isbn: "9784101010014" }
    token = css_select('input[name="provenance"]').first["value"]
    fields = { isbn13: "9784101010014" }
    post books_path, params: { book: fields.merge(title: ""), provenance: token }
    assert_response :unprocessable_content
    assert_select "p", text: /出典 openBD/
    assert_select 'input[name="provenance"]', count: 1

    post books_path, params: { book: fields.merge(title: "訂正後"), authors: "夏目， 漱石， 1867-1916", provenance: token }
    assert_equal [ "夏目漱石", "ナツメソウセキ" ], Book.last.authors.pick(:name, :name_kana)
  end

  test "editing a saved book preserves its ISBN and original source" do
    sign_in
    book = Book.create!(isbn13: "9784101010014", title: "吾輩は猫である")
    source = book.source_records.create!(source: "openbd", attribution: "openBD", payload: { "title" => book.title })
    author = Author.create!(name: "夏目 漱石")
    book.authorships.create!(author: author, position: 0)

    get "/books/#{book.id}/edit"
    assert_response :success
    assert_select 'input[name="book[title]"][value="吾輩は猫である"]'

    assert_no_difference [ "Book.count", "SourceRecord.count", "Author.count" ] do
      patch book_path(book), params: { book: { isbn13: "9784088820958", title: "吾輩は猫である（蔵書）" }, authors: author.name }
    end
    assert_redirected_to book_path(book)
    assert_equal "吾輩は猫である（蔵書）", book.reload.title
    assert_equal "9784101010014", book.isbn13
    assert_equal [ author ], book.authors.to_a
    assert_equal [ source ], book.source_records.to_a
    assert_equal({ "title" => "吾輩は猫である" }, source.reload.payload)
  end

  test "editing can reorder and reuse authors while keeping their roles" do
    sign_in
    book = Book.create!(isbn13: "9784101010014", title: "吾輩は猫である")
    author = Author.create!(name: "夏目 漱石")
    editor = Author.create!(name: "編集者")
    book.authorships.create!(author: author, position: 0, role: "著")
    book.authorships.create!(author: editor, position: 1, role: "編")

    assert_no_difference "Author.count" do
      patch book_path(book), params: { book: { title: book.title }, authors: "編集者\n夏目 漱石\n編集者" }
    end
    assert_redirected_to book_path(book)
    assert_equal [ [ editor.id, 0, "編" ], [ author.id, 1, "著" ] ],
      book.authorships.pluck(:author_id, :position, :role)
  end

  test "an invalid edit keeps saved metadata and authors" do
    sign_in
    book = Book.create!(isbn13: "9784101010014", title: "吾輩は猫である")
    author = Author.create!(name: "夏目 漱石")
    book.authorships.create!(author: author, position: 0)

    patch book_path(book), params: { book: { title: "", pages: 0 }, authors: "別の著者" }
    assert_response :unprocessable_content
    assert_select 'textarea[name="authors"]', text: "別の著者"
    assert_equal "吾輩は猫である", book.reload.title
    assert_equal [ author ], book.authors.to_a
  end

  private

  def sign_in
    user = User.create!(email_address: "reader@example.test", password: "test-password")
    post "/session", params: { email_address: user.email_address, password: "test-password" }
  end
end
