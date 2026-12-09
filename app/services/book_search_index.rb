module BookSearchIndex
  INSERT = <<~SQL.freeze
    INSERT INTO books_fts(rowid, title, subtitle, authors, publisher, memo)
    SELECT books.id, books.title, books.subtitle, (
      SELECT group_concat(authors.name, ' ' ORDER BY authorships.position)
      FROM authorships JOIN authors ON authors.id = authorships.author_id
      WHERE authorships.book_id = books.id
    ), books.publisher, books.memo
    FROM books
  SQL

  module_function

  def refresh(book)
    Book.with_connection do |connection|
      connection.transaction do
        remove(book)
        connection.execute("#{INSERT} WHERE books.id = #{connection.quote(book.id)}")
      end
    end
  end

  def remove(book)
    Book.with_connection do |connection|
      connection.execute("DELETE FROM books_fts WHERE rowid = #{connection.quote(book.id)}")
    end
  end

  def rebuild
    Book.with_connection do |connection|
      connection.transaction do
        connection.execute("DELETE FROM books_fts")
        connection.execute(INSERT)
      end
    end
  end
end
