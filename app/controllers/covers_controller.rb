class CoversController < ApplicationController
  allow_unauthenticated_access only: :public_show

  def show
    return head :not_found unless params[:variant].nil? || params[:variant] == "thumb"

    asset = Book.find_by(id: params[:book_id])&.cover_asset
    return head :not_found unless asset&.image&.attached?

    serve(asset, public: false)
  end

  def public_show
    request.session_options[:skip] = true
    publication = Publication.published.find_by(slug: params[:slug])
    asset = publication&.publication_items&.find_by(id: params[:publication_item_id])&.book&.cover_asset
    return head :not_found unless asset&.publicly_visible?

    serve(asset, public: true)
  end

  def preview
    publication = Publication.find_by(id: params[:publication_id])
    asset = publication&.publication_items&.find_by(id: params[:publication_item_id])&.book&.cover_asset
    return head :not_found unless asset&.publicly_visible?

    serve(asset, public: false)
  end

  private

  def serve(asset, public:)
    expires_in(public ? 1.minute : 1.day, public: public)
    variant = asset.image.variant(:thumb)
    if stale?(etag: [ asset.image.blob.checksum, variant.variation.digest ], public: public, template: false)
      send_data variant.processed.download, type: "image/webp", disposition: "inline"
    end
  rescue ActiveStorage::FileNotFoundError
    no_store
    head :not_found
  end
end
