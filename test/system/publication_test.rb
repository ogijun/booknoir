require "application_system_test_case"

class PublicationSystemTest < ApplicationSystemTestCase
  test "curates a public reading list and later unpublishes it" do
    WebMock.disable_net_connect!(allow_localhost: true)
    first = Book.create!(title: "吾輩は猫である", isbn13: "9784101010014")
    second = Book.create!(title: "漫画の世界", isbn13: "9784088820958")
    shelf = Shelf.create!(name: "推薦")
    shelf.shelvings.create!(book: second)
    sign_in

    click_on "公開リストを作成"
    fill_in "タイトル", with: "今日の選書"
    click_on "保存"
    fill_in "ISBN または書名", with: first.title
    click_on "蔵書を検索"
    click_on "吾輩は猫であるを追加"
    assert_selector "h3", text: first.title
    select shelf.name, from: "棚"
    click_on "棚から取り込む"

    within "li", text: second.title do
      click_on "上へ"
    end
    assert_equal [ second.title, first.title ], all("ol h3").map(&:text)
    within "li", text: first.title do
      click_on "上へ"
    end
    assert_equal [ first.title, second.title ], all("ol h3").map(&:text)
    within "li", text: first.title do
      fill_in "公開コメント", with: "おすすめの一冊"
      click_on "コメントを保存"
    end

    click_on "公開する"
    assert_text "最大1分表示されることがあります"
    public_path = find_link("公開ページを開く")[:href]
    visit books_path
    click_on "ログアウト"
    assert_field "email_address"

    visit public_path
    assert_equal [ first.title, second.title ], all(".publication-entry h2").map(&:text)
    assert_text "おすすめの一冊"
    sign_in
    click_on "今日の選書"
    click_on "非公開にする"
    assert_button "公開する"
    visit public_path
    page.refresh
    assert_no_text "今日の選書"
    assert_equal 404, page.evaluate_script("performance.getEntriesByType('navigation')[0].responseStatus")
  end

  private

  def sign_in
    visit publications_path
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "password"
    click_on "Sign in"
    assert_selector "h1", text: "公開リスト"
  end
end
