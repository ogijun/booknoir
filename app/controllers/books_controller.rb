class BooksController < ApplicationController
  before_action :set_book, only: %i[ show edit update ]

  def index
    @books = Book.order(:title, :id)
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
    @authors = @book.authors.map(&:name).join("\n")
  end

  def update
    @authors = params[:authors].to_s
    Book.transaction do
      @book.update!(book_params)
      @book.replace_authors!(@authors) if params.key?(:authors)
    end
    redirect_to @book, status: :see_other
  rescue ActiveRecord::RecordInvalid => error
    @book.errors.add(:base, "保存できませんでした。入力内容を確認してください。") unless error.record == @book
    render :edit, status: :unprocessable_content
  end

  private

  def set_book
    @book = Book.find(params[:id])
  end

  def book_params
    params.expect(book: %i[ title subtitle volume publisher published_on published_text pages language description binding acquired_on location status memo ])
  end
end
