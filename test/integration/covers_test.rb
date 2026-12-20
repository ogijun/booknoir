require "test_helper"
require_relative "../test_helpers/cover_test_helper"

class CoversTest < ActionDispatch::IntegrationTest
  include CoverTestHelper

  setup do
    @book = Book.create!(isbn13: "9784101010014", title: "表紙あり")
    @other = Book.create!(isbn13: "9784088820958", title: "外部表紙")
    @own = attach_cover(@book)
    @external = attach_cover(@other, kind: :delicious_library)
    @publication = Publication.create!(title: "選書", published_at: Time.current)
    @item = @publication.publication_items.create!(book: @book)
    @external_item = @publication.publication_items.create!(book: @other)
    other_list = Publication.create!(title: "別", published_at: Time.current)
    @foreign_item = other_list.publication_items.create!(book: @book)
  end

  test "private route is authenticated and serves a WebP thumbnail conditionally" do
    get book_cover_path(@book, variant: "thumb")
    assert_redirected_to new_session_path
    sign_in_as(users(:one))
    get book_cover_path(@book, variant: "thumb")
    assert_response :ok
    assert_equal "image/webp", response.media_type
    assert_includes response.headers["Cache-Control"], "private"
    get book_cover_path(@book, variant: "thumb"), headers: { "If-None-Match" => response.headers.fetch("ETag") }
    assert_response :not_modified
    get book_cover_path(@book, variant: "original")
    assert_response :not_found
  end

  test "public route serves only public own images in the current published list" do
    get public_cover_path(@publication.slug, @item.id)
    assert_response :not_found
    assert_nil response.headers["Set-Cookie"]
    @own.update!(public: true)
    get public_cover_path(@publication.slug, @item.id)
    assert_response :ok
    assert_equal "image/webp", response.media_type
    assert_includes response.headers["Cache-Control"], "public"
    assert_nil response.headers["Set-Cookie"]
    etag = response.headers.fetch("ETag")

    get public_cover_path(@publication.slug, @foreign_item.id)
    assert_response :not_found
    @external.update_columns(public: true)
    get public_cover_path(@publication.slug, @external_item.id)
    assert_response :not_found
    @publication.update!(published_at: nil)
    get public_cover_path(@publication.slug, @item.id), headers: { "If-None-Match" => etag }
    assert_response :not_found
  end

  test "only own covers can be made public in the editing form" do
    assert_not @external.update(public: true)
    sign_in_as(users(:one))
    patch book_path(@book), params: { book: { title: @book.title }, cover_public: "1" }
    assert @own.reload.public?
    patch book_path(@other), params: { book: { title: @other.title }, cover_public: "1" }
    assert_not @external.reload.public?
    assert_not Rails.application.routes.routes.any? { |route| route.path.spec.to_s.start_with?("/rails/active_storage") }
  end

  test "regenerating a publication URL also revokes its old cover URLs" do
    @own.update!(public: true)
    old_url = public_cover_path(@publication.slug, @item.id)
    get old_url
    assert_response :ok
    etag = response.headers.fetch("ETag")

    sign_in_as(users(:one))
    post regenerate_url_publication_path(@publication)
    get old_url, headers: { "If-None-Match" => etag }
    assert_response :not_found
    get public_cover_path(@publication.reload.slug, @item.id)
    assert_response :ok
  end
end
