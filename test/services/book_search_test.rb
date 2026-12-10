require "test_helper"

class BookSearchTest < ActiveSupport::TestCase
  setup do
    @book = Book.create!(isbn13: "9784101010014", title: "吾輩は猫である", memo: "文豪の小説")
    @book.replace_authors!("夏目漱石")
    @other = Book.create!(isbn13: "9784088820958", title: "漫画の世界", status: :wanted)
  end

  test "matches long and short terms together, including authors and memo" do
    assert_equal [ @book ], BookSearch.call(q: "漱石 文豪の小説").to_a
    assert_empty BookSearch.call(q: "漱石 漫画の世界")
    assert_empty BookSearch.call(q: "%")
    assert_empty BookSearch.call(q: '" OR')
  end

  test "intersects status, shelf and tags" do
    shelf = Shelf.create!(name: "文庫")
    shelf.shelvings.create!(book: @book)
    @book.replace_tags!("文学")
    @other.replace_tags!("文学")
    assert_equal [ @book ], BookSearch.call(status: "owned", shelf_id: shelf.id, tag: "文学").to_a
    assert_empty BookSearch.call(status: "wanted", shelf_id: shelf.id, tag: "文学")
  end

  test "refreshes author and book changes and removes deleted entries" do
    @book.replace_authors!("芥川龍之介")
    @book.update!(title: "羅生門")
    assert_equal [ @book ], BookSearch.call(q: "龍之介 羅生門").to_a
    assert_empty BookSearch.call(q: "夏目漱石")
    @book.destroy!
    assert_empty BookSearch.call(q: "龍之介")
    assert_empty Book.connection.select_rows("SELECT rowid FROM books_fts WHERE books_fts MATCH '龍之介'")
  end

  test "rebuild restores missing entries" do
    Book.connection.execute("DELETE FROM books_fts")
    assert_empty BookSearch.call(q: "吾輩は猫")
    BookSearchIndex.rebuild
    assert_equal [ @book ], BookSearch.call(q: "吾輩は猫").to_a
  end

  test "matches a short term in memo" do
    assert_equal [ @book ], BookSearch.call(q: "文豪").to_a
  end

  test "treats control characters as word boundaries" do
    assert_equal [ @book ], BookSearch.call(q: "文豪の小説\0夏目漱石").to_a
  end

  test "uses only the first ten terms" do
    words = [ "夏目漱石" ] * 10 + [ "ありません" ] * 1000
    assert_equal [ @book ], BookSearch.call(q: words.join(" ")).to_a
  end

  test "rolls back book changes if the index cannot be written" do
    Book.connection.execute("DROP TABLE books_fts")

    assert_raises(ActiveRecord::StatementInvalid) { @book.update!(title: "変更") }
    assert_equal "吾輩は猫である", @book.reload.title

    assert_raises(ActiveRecord::StatementInvalid) { @book.destroy! }
    assert Book.exists?(@book.id)
  end
end
