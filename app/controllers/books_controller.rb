class BooksController < ApplicationController
  SHELF_PAGE_SIZE = 200

  before_action :set_book, only: %i[ show edit update ]

  def index
    load_shelf_page
    return redirect_to books_path(@filters.to_h) if @page > 1 && @books.empty?

    @shelves = Shelf.order(:position, :id)
    @tags = Tag.order(:name)
  end

  def shelf_page
    load_shelf_page
    if turbo_frame_request_id == "shelf_page_#{@page}"
      render :shelf_page
    else
      redirect_to books_path(@filters.to_h.merge(page: @page))
    end
  end

  def show
  end

  def new
  end

  def create
    @book = Book.new(book_params)
    @book.isbn13 = Isbn.from_input(params.dig(:book, :isbn13))
    @book.isbn10 = Isbn.to_isbn10(@book.isbn13) if @book.isbn13
    @authors = params[:authors].to_s
    @provenance = params[:provenance].to_s
    source = @provenance.present? ? LookupProvenance.verify(@provenance) : nil
    if @provenance.present? && (source.nil? || source.fetch(:isbn13) != @book.isbn13)
      @provenance = nil
      @book.errors.add(:base, "照会結果を確認できません。入力内容を確認して手入力として保存できます。")
      return render :confirm, status: :unprocessable_content
    end

    @attribution = source&.fetch(:attribution)
    @book.looked_up_at = source&.fetch(:fetched_at)
    Book.transaction do
      @book.save!
      @book.replace_authors!(@authors, readings: source&.fetch(:author_readings, {}) || {})
      @book.source_records.create!(source ? source.except(:isbn13, :author_readings) : { source: "manual", attribution: "手入力" })
    end
    redirect_to @book, status: :see_other
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => error
    existing = Book.find_by(isbn13: @book.isbn13)
    return redirect_to existing, status: :see_other if existing

    @book.errors.add(:base, "保存できませんでした。入力内容を確認してください。") unless error.respond_to?(:record) && error.record == @book
    render :confirm, status: :unprocessable_content
  end

  def edit
    @shelves = Shelf.order(:position, :id)
    @selected_shelves = @book.shelf_ids
    @tag_names = @book.tags.order(:name).pluck(:name).join(", ")
    @authors = @book.authors.map(&:name).join("\n")
  end

  def update
    @authors = params[:authors].to_s
    @shelves = Shelf.order(:position, :id)
    selected = params.slice(:shelf_ids).permit(shelf_ids: [])[:shelf_ids]
    @selected_shelves = selected ? selected.filter_map { |id| Integer(id, exception: false) } : @book.shelf_ids
    @tag_names = params[:tag_names].to_s
    Book.transaction do
      @book.update!(book_params)
      @book.replace_authors!(@authors) if params.key?(:authors)
      @book.replace_shelves!(@selected_shelves) if selected
      @book.replace_tags!(@tag_names) if params.key?(:tag_names)
      if params.key?(:cover_public) && @book.cover_asset&.own?
        @book.cover_asset.update!(public: params[:cover_public] == "1")
      end
    end
    redirect_to @book, status: :see_other
  rescue ActiveRecord::RecordInvalid => error
    @book.errors.add(:base, "保存できませんでした。入力内容を確認してください。") unless error.record == @book
    render :edit, status: :unprocessable_content
  end

  private

  def load_shelf_page
    @filters = params.slice(:q, :status, :shelf_id, :tag).permit(:q, :status, :shelf_id, :tag)
    @page = params[:page].to_s.to_i.clamp(1, 1_000_000)
    # Concurrent edits may move entries between OFFSET pages in this private catalog.
    books = BookSearch.call(@filters).includes(:authors, cover_asset: { image_attachment: :blob }).order(:title, :id)
      .offset((@page - 1) * SHELF_PAGE_SIZE).limit(SHELF_PAGE_SIZE + 1).to_a
    @next_page = @page + 1 if books.length > SHELF_PAGE_SIZE
    @books = books.first(SHELF_PAGE_SIZE)
  end

  def set_book
    @book = Book.find(params[:id])
  end

  def book_params
    params.expect(book: %i[ title subtitle volume publisher published_on published_text pages language description binding acquired_on location status memo ])
  end
end
