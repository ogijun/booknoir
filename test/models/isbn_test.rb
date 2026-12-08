require "test_helper"

class IsbnTest < ActiveSupport::TestCase
  test "ISBN-10 の末尾 X も扱える" do
    assert_equal "9784000000086", Isbn.from_input("400000008X")
    assert_equal "9784000000086", Isbn.from_input("400000008x")
  end

  test "ISBN はハイフン付きでも、10桁でも13桁でも ISBN-13 にそろえる" do
    assert_equal "9784088820958", Isbn.from_input("978-4-08-882095-8")
    assert_equal "9784088820958", Isbn.from_input("4-08-882095-9")
    assert_equal "9784088820958", Isbn.from_input(" 9784088820958 ")
  end

  test "ISBN 接頭辞と Unicode の区切り文字を読む" do
    assert_equal "9784101010014", Isbn.from_input("ISBN978–4ー10−101001–4")
    assert_equal "9784101010014", Isbn.from_input("ISBN-13: 978 4-10-101001-4")
    assert_equal "9784101010014", Isbn.from_input("ISBN: 4-10-101001-3")
  end

  test "全角の数字やハイフンも読む" do
    assert_equal "9784088820958", Isbn.from_input("９７８－４－０８－８８２０９５－８")
  end


  test "チェック数字が合わないものは ISBN として扱わない" do
    assert_nil Isbn.from_input("4088820950")
    assert_nil Isbn.from_input("9784088820959")
  end

  test "URL や空は nil" do
    assert_nil Isbn.from_input("https://example.com/dp/4088820959")
    assert_nil Isbn.from_input("")
    assert_nil Isbn.from_input(nil)
    assert_nil Isbn.from_input("abc")
  end
end
