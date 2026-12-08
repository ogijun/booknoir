require "test_helper"

class BookTest < ActiveSupport::TestCase
  test "ISBN and title are required and catalog states have defaults" do
    book = Book.new
    assert_not book.valid?
    assert book.errors[:isbn13].present?
    assert book.errors[:title].present?

    book.update!(isbn13: "9784101010014", title: "吾輩は猫である")
    assert_equal "owned", book.reload.status
    assert_equal "none", book.cover_status
    assert_not Book.new(isbn13: book.isbn13, title: "重複").valid?
    assert_not Book.new(isbn13: "9784101010015", title: "チェック数字不正").valid?
  end

  test "partial publication dates are normalized only for display" do
    { "200306" => "2003-06", "2003.6" => "2003-06", "2003" => "2003" }.each do |raw, label|
      book = Book.new(published_text: raw)
      assert_equal label, book.publication_label
      assert_equal raw, book.published_text
      assert_nil BookCandidate.publication_date(raw)
    end
    assert_equal Date.new(2003, 6, 4), BookCandidate.publication_date("2003.6.4")
  end
end
