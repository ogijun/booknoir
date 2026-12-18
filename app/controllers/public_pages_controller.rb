class PublicPagesController < ApplicationController
  allow_unauthenticated_access
  layout "publication"

  def show
    request.session_options[:skip] = true
    publication = Publication.published.find_by(slug: params[:slug])
    return head :not_found unless publication
    items = publication.publication_items.includes(book: [ :authors, :source_records, { cover_asset: { image_attachment: :blob } } ]).to_a
    @entries = items.map { |item| PublicEntry.from_item(item) }
    @title = publication.title
    @description = publication.description
    @canonical_url = public_publication_url(publication.slug)

    response.headers["X-Robots-Tag"] = "noindex"
    expires_in 1.minute, public: true
    fresh_when(etag: [ @title, @description, @canonical_url, @entries.to_json ], public: true)
  end
end
