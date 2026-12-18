require "application_system_test_case"
require_relative "../test_helpers/cover_test_helper"

class CoversSystemTest < ApplicationSystemTestCase
  include CoverTestHelper

  test "uses stored cover images on shelves and only public own covers on reading lists" do
    WebMock.disable_net_connect!(allow_localhost: true)
    own = Book.create!(isbn13: "9784101010014", title: "自作表紙")
    external = Book.create!(isbn13: "9784088820958", title: "外部表紙")
    hidden = Book.create!(isbn13: "9784000000086", title: "非公開表紙")
    attach_cover(own, public: true)
    attach_cover(external, kind: :delicious_library)
    attach_cover(hidden)
    publication = Publication.create!(title: "表紙のあるリスト", published_at: Time.current)
    [ own, external, hidden ].each { |book| publication.publication_items.create!(book: book) }

    visit books_path
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "password"
    click_on "Sign in"
    within ".shelf-grid" do
      assert_selector "img[alt='自作表紙']" do
        page.evaluate_script("document.querySelector(\"img[alt='自作表紙']\").naturalWidth > 0")
      end
      assert_selector "img[alt='外部表紙']"
    end
    click_on "ログアウト"
    assert_field "email_address"

    visit public_publication_path(publication.slug)
    assert_selector "img[alt='自作表紙']" do
      page.evaluate_script("document.querySelector(\"img[alt='自作表紙']\").naturalWidth > 0")
    end
    assert_no_selector "img[alt='外部表紙'], img[alt='非公開表紙']"
    assert_no_selector "img[src^='/books/']"
  end
end
