class PublicationsController < ApplicationController
  before_action :set_publication, except: %i[ index new create ]

  def index
    @publications = Publication.order(:title, :id)
  end

  def new
    @publication = Publication.new
  end

  def create
    @publication = Publication.new(publication_params)
    if @publication.save
      redirect_to edit_publication_path(@publication), status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    load_editor
  end

  def update
    if @publication.update(publication_params)
      redirect_to edit_publication_path(@publication), status: :see_other
    else
      load_editor
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @publication.destroy!
    redirect_to publications_path, status: :see_other
  end

  def publish
    @publication.with_lock do
      @publication.update!(published_at: Time.current) unless @publication.published_at
    end
    redirect_to edit_publication_path(@publication), status: :see_other
  end

  def unpublish
    @publication.update!(published_at: nil)
    redirect_to edit_publication_path(@publication), status: :see_other
  end

  def regenerate_url
    @publication.regenerate_url!
    redirect_to edit_publication_path(@publication), notice: "公開 URL を再発行しました。", status: :see_other
  end

  def preview
    @title = @publication.title
    @description = @publication.description
    @canonical_url = public_publication_url(@publication.slug)
    @entries = @publication.publication_items.includes(book: [ :authors, :source_records, { cover_asset: { image_attachment: :blob } } ]).map { |item| PublicEntry.from_item(item, preview: true) }
    no_store
    response.headers["X-Robots-Tag"] = "noindex"
    render "public_pages/show", layout: "publication"
  end

  def import_shelf
    shelf = Shelf.find(params[:shelf_id])
    @publication.append_books!(shelf.shelvings.pluck(:book_id))
    redirect_to edit_publication_path(@publication), status: :see_other
  end

  private

  def set_publication
    @publication = Publication.find(params[:id])
  end

  def publication_params
    params.expect(publication: %i[ title description ])
  end

  def load_editor
    @items = @publication.publication_items.includes(:book)
    @shelves = Shelf.order(:position, :id)
    @query = params[:q].to_s.strip
    return if @query.blank?

    isbn = Isbn.from_input(@query)
    matches = isbn ? Book.where(isbn13: isbn) : BookSearch.call(q: @query)
    @matches = matches.where.not(id: @publication.publication_items.reorder(nil).select(:book_id)).order(:title, :id).limit(30)
  end
end
