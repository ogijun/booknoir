class LookupsController < ApplicationController
  def create
    @isbn = params[:isbn].to_s
    isbn13 = Isbn.from_input(@isbn)
    unless isbn13
      flash.now[:alert] = "有効な ISBN を入力してください。"
      return render "books/new", status: :unprocessable_content
    end

    result = params[:manual] == "1" ? Book.find_by(isbn13: isbn13) : BookLookup.call(isbn13)
    return redirect_to result, status: :see_other if result.is_a?(Book)

    @book = Book.new(isbn13: isbn13, isbn10: Isbn.to_isbn10(isbn13))
    if result
      @book.assign_attributes(result.to_h.slice(:title, :subtitle, :volume, :publisher, :published_text, :published_on, :pages, :description, :binding))
      @authors = result.authors.join("\n")
      @provenance = LookupProvenance.sign(result)
      @attribution = result.attribution
    end
    respond_to do |format|
      format.html { render "books/confirm" }
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("book-registration", template: "books/confirm", formats: [ :html ])
      end
    end
  end
end
