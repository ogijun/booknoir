require "zlib"

module BooksHelper
  def book_cover_color(book)
    "book-cover--hue-#{Zlib.crc32(book.isbn13) % 12}"
  end
end
