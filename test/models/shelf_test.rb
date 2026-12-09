require "test_helper"

class ShelfTest < ActiveSupport::TestCase
  test "membership is ordered independently on each shelf and unique" do
    shelf = Shelf.create!(name: "文庫")
    first = Book.create!(isbn13: "9784101010014", title: "猫")
    second = Book.create!(isbn13: "9784088820958", title: "漫画")
    shelf.shelvings.create!(book: first, position: 2)
    shelf.shelvings.create!(book: second, position: 1)
    assert_equal [ second, first ], shelf.books.to_a
    assert_not shelf.shelvings.build(book: first).valid?
  end

  test "tags normalize and reuse names" do
    book = Book.create!(isbn13: "9784101010014", title: "猫")
    tag = Tag.create!(name: "ＳＦ")
    book.replace_tags!(" SF,　文学, SF ")
    assert_equal [ tag.name, "文学" ], book.tags.order(:id).pluck(:name)
  end
end
