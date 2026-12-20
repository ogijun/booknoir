require "test_helper"

class PublicationTest < ActionDispatch::IntegrationTest
  setup do
    @publication = Publication.create!(title: "読書案内", description: "公開の解説")
    @book = Book.create!(title: "吾輩は猫である", isbn13: "9784101010014",
      memo: "秘密メモ", location: "秘密の場所", acquired_on: "2001-02-03",
      status: :lent, description: "秘密の紹介")
    @book.replace_tags!("秘密タグ")
    @book.replace_shelves!([ Shelf.create!(name: "秘密棚").id ])
    @book.source_records.create!(source: :manual, url: "https://example.org/manual", attribution: "手入力")
    @book.source_records.create!(source: :ndl, url: "https://example.org/source", attribution: "公開出典")
    @publication.publication_items.create!(book: @book, note: "公開コメント")
    @path = "/p/#{@publication.slug}"
  end

  test "anonymous publication exposes only public entries and cache metadata" do
    @publication.update!(published_at: Time.current)
    get @path
    assert_response :ok
    assert_select "h1", "読書案内"
    assert_select "a[href='https://example.org/source']", "公開出典"
    assert_select "a[href='https://example.org/manual']", count: 0
    assert_includes response.body, "公開コメント"
    %w[秘密メモ 秘密の場所 2001-02-03 lent 貸出中 秘密の紹介 秘密タグ 秘密棚].each do |value|
      assert_not_includes response.body, value
    end
    assert_select 'a[href^="/books"], a[href^="/shelves"], a[href^="/session"]', count: 0
    assert_select 'meta[name="robots"][content="noindex"]'
    %w[og:title og:description og:url og:type].each { |property| assert_select "meta[property='#{property}']" }
    assert_select 'meta[name="twitter:card"][content="summary"]'
    assert_equal "noindex", response.headers["X-Robots-Tag"]
    assert_nil response.headers["Set-Cookie"]
    assert_includes response.headers["Cache-Control"], "public"
    assert_includes response.headers["Cache-Control"], "max-age=60"
    assert_nil response.headers["Last-Modified"]
    etag = response.headers.fetch("ETag")
    get @path, headers: { "If-None-Match" => etag }
    assert_response :not_modified
    assert_nil response.headers["Set-Cookie"]

    @book.replace_authors!("夏目漱石")
    get @path, headers: { "If-None-Match" => etag }
    assert_response :ok
    assert_includes response.body, "夏目漱石"
  end

  test "draft and unknown slugs are not visible" do
    get @path
    assert_response :not_found
    get "/p/unknown"
    assert_response :not_found
  end

  test "management is authenticated and preserves the slug" do
    get "/publications"
    assert_redirected_to new_session_path
    sign_in_as(users(:one))
    get "/publications/#{@publication.id}/preview"
    assert_response :ok
    assert_includes response.body, "公開コメント"
    patch "/publications/#{@publication.id}", params: { publication: { title: "改題", slug: "override" } }
    assert_equal @path, "/p/#{@publication.reload.slug}"
    assert_equal "改題", @publication.title
  end

  test "import copies membership and order, and items can be moved edited and removed" do
    sign_in_as(users(:one))
    shelf = Shelf.create!(name: "推薦")
    second = Book.create!(title: "漫画の世界", isbn13: "9784088820958")
    shelf.shelvings.create!(book: second, position: 1)
    shelf.shelvings.create!(book: @book, position: 2)
    path = "/publications/#{@publication.id}"
    post "#{path}/import_shelf", params: { shelf_id: shelf.id }
    assert_equal [ @book.id, second.id ], @publication.publication_items.pluck(:book_id)
    shelf.destroy!
    item = @publication.publication_items.find_by!(book: second)
    patch "#{path}/items/#{item.id}", params: { direction: "up" }
    assert_equal [ second.id, @book.id ], @publication.publication_items.pluck(:book_id)
    patch "#{path}/items/#{item.id}", params: { publication_item: { note: "推薦文" } }
    assert_equal "推薦文", item.reload.note
    delete "#{path}/items/#{item.id}"
    assert_equal [ @book.id ], @publication.publication_items.pluck(:book_id)
  end

  test "admin can create, add by the search result, publish, unpublish and delete" do
    sign_in_as(users(:one))
    post publications_path, params: { publication: { title: "選書" } }
    publication = Publication.find_by!(title: "選書")
    assert_redirected_to edit_publication_path(publication)

    [ @book.isbn13, "吾輩は猫" ].each do |query|
      get edit_publication_path(publication), params: { q: query }
      assert_select "button", text: "吾輩は猫であるを追加"
    end
    assert_difference "PublicationItem.count", 1 do
      2.times { post publication_items_path(publication), params: { book_id: @book.id } }
    end
    post publish_publication_path(publication)
    get public_publication_path(publication.slug)
    assert_response :ok
    delete unpublish_publication_path(publication)
    get public_publication_path(publication.slug)
    assert_response :not_found
    assert_no_difference "Book.count" do
      delete publication_path(publication)
    end
    assert_not Publication.exists?(publication.id)
  end

  test "public ETag tracks comments and sources and never validates an unpublished list" do
    @publication.update!(published_at: Time.current)
    get @path
    first_etag = response.headers.fetch("ETag")
    @book.update!(memo: "私蔵メモの改訂")
    get @path, headers: { "If-None-Match" => first_etag }
    assert_response :not_modified
    @publication.publication_items.sole.update!(note: "コメント変更")
    get @path, headers: { "If-None-Match" => first_etag }
    assert_response :ok
    second_etag = response.headers.fetch("ETag")
    assert_not_equal first_etag, second_etag

    @book.source_records.find_by!(source: :ndl).update!(url: "https://reader:password@example.org/updated")
    get @path, headers: { "If-None-Match" => second_etag }
    assert_response :ok
    third_etag = response.headers.fetch("ETag")
    assert_not_equal second_etag, third_etag
    assert_select "a[href='https://example.org/updated']"
    assert_not_includes response.body, "reader:password"

    @publication.update!(published_at: nil)
    get @path, headers: { "If-None-Match" => third_etag }
    assert_response :not_found
    assert_nil response.headers["Set-Cookie"]
    get "/p/does-not-exist"
    assert_response :not_found
    assert_nil response.headers["Set-Cookie"]
  end

  test "public entry source is namespaced, publication slug is readonly, and public text has limits" do
    assert_equal "PublicEntry::Source", PublicEntry::Source.name
    assert_raises(ActiveRecord::ReadonlyAttributeError) { @publication.slug = "replacement" }
    @publication.assign_attributes(title: "本" * 201, description: "本" * 2001)
    assert_not @publication.valid?
    assert @publication.errors[:title].any?
    assert @publication.errors[:description].any?
    item = @publication.publication_items.sole
    item.note = "本" * 1001
    assert_not item.valid?
    assert item.errors[:note].any?
  end

  test "regenerating a published URL revokes the old slug without changing its contents" do
    @publication.update!(published_at: Time.current)
    original = @publication.attributes
    item = @publication.publication_items.sole
    get @path
    etag = response.headers.fetch("ETag")

    post "/publications/#{@publication.id}/regenerate_url"
    assert_redirected_to new_session_path
    assert_equal original["slug"], @publication.reload.slug

    sign_in_as(users(:one))
    post regenerate_url_publication_path(@publication)
    assert_redirected_to edit_publication_path(@publication)
    @publication.reload
    assert_not_equal original["slug"], @publication.slug
    assert_match(/\A[A-Za-z0-9]{24}\z/, @publication.slug)
    assert_equal original.except("slug", "updated_at"), @publication.attributes.except("slug", "updated_at")
    assert_equal [ item ], @publication.publication_items.to_a

    get @path, headers: { "If-None-Match" => etag }
    assert_response :not_found
    get public_publication_path(@publication.slug)
    assert_response :ok
    assert_select 'meta[property="og:url"][content=?]', public_publication_url(@publication.slug)
    assert_includes response.body, "公開コメント"
  end

  test "regenerating a draft prevents the old URL reviving on publication" do
    sign_in_as(users(:one))
    post regenerate_url_publication_path(@publication)
    @publication.reload
    assert_nil @publication.published_at
    get public_publication_path(@publication.slug)
    assert_response :not_found
    post publish_publication_path(@publication)
    get @path
    assert_response :not_found
    get public_publication_path(@publication.reload.slug)
    assert_response :ok
  end
end
