class PublicPagesController < ApplicationController
  allow_unauthenticated_access
  layout "publication"

  def show
    request.session_options[:skip] = true
    publication = Publication.published.find_by!(slug: params[:slug])
    items = publication.publication_items.includes(book: [ :authors, :source_records ]).to_a
    @entries = items.map { |item| PublicEntry.from_item(item) }
    @title = publication.title
    @description = publication.description
    @canonical_url = public_publication_url(publication.slug)

    response.headers["X-Robots-Tag"] = "noindex"
    expires_in 5.minutes, public: true
    updated_at = ([ publication.updated_at ] + items.flat_map { |item| [ item.updated_at, item.book.updated_at ] }).max
    fresh_when(etag: [ publication.cache_key_with_version, @canonical_url, @entries.to_json ], last_modified: updated_at, public: true)
  end
end
