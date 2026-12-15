require "application_system_test_case"

class ShelfSystemTest < ApplicationSystemTestCase
  setup do
    WebMock.disable_net_connect!(allow_localhost: true)
    @book = Book.create!(isbn13: "9784101010014", title: "吾輩は猫である", memo: "新潮文庫の蔵書")
    @book.replace_authors!("夏目漱石")
    @other = Book.create!(isbn13: "9784088820958", title: "漫画の世界", status: :wanted)
    @shelf = Shelf.create!(name: "お気に入り")
    @shelf.shelvings.create!(book: @book)
    @book.replace_tags!("文学")
    @other.replace_tags!("漫画")
    user = users(:one)
    visit books_path
    fill_in "email_address", with: user.email_address
    fill_in "password", with: "password"
    click_on "Sign in"
    assert_selector "h1", text: "蔵書一覧"
  end

  test "loads the next section when its frame approaches the viewport" do
    rows = 201.times.map do |number|
      digits = format("978000%06d", number)
      { isbn13: "#{digits}#{Isbn.check13(digits)}", title: format("追加本 %03d", number) }
    end
    Book.insert_all!(rows)
    visit books_path(q: "追加", status: "owned")
    assert_link "追加本 000"
    assert_no_link "追加本 200", wait: 0
    frame = find("turbo-frame[loading='lazy']", visible: :all)
    assert_equal "shelf_page_2", frame[:id]
    page.execute_script("arguments[0].scrollIntoView({ block: 'center' })", frame)
    assert_link "追加本 200"
    assert_no_link @other.title
    click_on "追加本 200"
    within "turbo-frame#book_detail" do
      assert_selector "h1", text: "追加本 200"
    end
  end

  test "preserves shelf position across sections and shows a previous link" do
    rows = 401.times.map do |number|
      digits = format("978000%06d", number)
      { isbn13: "#{digits}#{Isbn.check13(digits)}", title: format("棚の本 %03d", number) }
    end
    @shelf.shelvings.update_all(position: 500)
    ids = Book.insert_all!(rows, returning: [ :id ]).rows.flatten
    Shelving.insert_all!(ids.reverse.each_with_index.map { |id, position| { book_id: id, shelf_id: @shelf.id, position: position } })

    visit books_path(shelf_id: @shelf.id)
    assert_link "棚の本 400"
    frame = find("#shelf_page_2", visible: :all)
    page.execute_script("arguments[0].scrollIntoView({ block: 'center' })", frame)
    within "#shelf_page_2" do
      assert_link "棚の本 200"
      assert_link "棚の本 001"
      assert_no_link "棚の本 000"
    end
    third = find(".shelf-catalog > #shelf_page_3", visible: :all)
    page.execute_script("arguments[0].scrollIntoView({ block: 'center' })", third)
    within "#shelf_page_3" do
      assert_link "棚の本 000"
    end

    visit books_path(shelf_id: @shelf.id, page: 2)
    assert_link "前の段へ", href: books_path(shelf_id: @shelf.id, page: 1)
    visit books_path(shelf_id: @shelf.id, page: 20)
    assert_current_path books_path(shelf_id: @shelf.id)
    assert_link "棚の本 400"
  end

  test "shows covers with title and lead author" do
    assert_equal "grid", page.evaluate_script("getComputedStyle(document.querySelector('.shelf-grid')).display")
    within ".shelf-grid" do
      assert_link @book.title
      assert_text "夏目漱石"
      assert_link @other.title
    end
  end

  test "searches title and author terms together" do
    fill_in "検索語", with: "吾輩は猫 漱石"
    click_on "検索"
    assert_link @book.title
    assert_no_link @other.title
  end

  test "combines status, shelf and tag filters" do
    select "所蔵", from: "状態"
    select @shelf.name, from: "棚"
    select "文学", from: "タグ"
    click_on "検索"
    assert_link @book.title
    assert_no_link @other.title
  end

  test "opens a book in the detail frame and also supports direct visits" do
    visit books_path
    assert_selector "turbo-frame#book_detail:defined", visible: :all
    click_on @book.title
    within "turbo-frame#book_detail" do
      assert_text "新潮文庫の蔵書"
      assert_link "編集"
    end
    assert_current_path books_path
    visit book_path(@book)
    assert_text "新潮文庫の蔵書"
  end

  test "assigns and clears shelves and tags from book editing" do
    visit edit_book_path(@other)
    check @shelf.name
    fill_in "タグ（カンマ区切り）", with: "ＳＦ, 漫画"
    click_on "保存"
    assert_current_path book_path(@other)
    @other.reload
    assert_includes @other.shelves.pluck(:id), @shelf.id
    assert_includes @other.tags.pluck(:name), "SF"

    click_on "編集"
    uncheck @shelf.name
    fill_in "タグ（カンマ区切り）", with: ""
    click_on "保存"
    assert_current_path book_path(@other)
    @other.reload
    assert_empty @other.shelves
    assert_empty @other.tags
  end

  test "creates edits and deletes shelves" do
    click_on "棚を管理"
    click_on "棚を作成"
    fill_in "棚の名前", with: "新しい棚"
    click_on "保存"
    click_on "新しい棚を編集"
    fill_in "棚の名前", with: "読書会"
    click_on "保存"
    assert_link "読書会", href: books_path(shelf_id: Shelf.find_by!(name: "読書会").id)
    visit shelves_path
    assert_selector("form[data-turbo-confirm]", minimum: 1) do
      page.evaluate_script("Boolean(window.Turbo?.session?.started)")
    end
    dismiss_confirm("棚を削除しますか？本は消えません。") do
      within("li", text: "読書会") { click_on "削除" }
    end
    assert_link "読書会"

    accept_confirm("棚を削除しますか？本は消えません。") do
      within("li", text: "読書会") { click_on "削除" }
    end
    assert_no_link "読書会"
  end
end
