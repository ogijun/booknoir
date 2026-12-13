module BooksHelper
  def book_cover_color(book)
    PublicEntry.cover_class(book.isbn13)
  end
end
