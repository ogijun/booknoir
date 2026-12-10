module BookSearch
  module_function

  def call(params)
    books = Book.all
    if params[:shelf_id].present?
      books = books.joins(:shelvings).where(shelvings: { shelf_id: params[:shelf_id] }).order("shelvings.position")
    end
    books = books.where(status: params[:status]) if params[:status].present?
    if params[:tag].present?
      books = books.where(id: Tagging.where(tag_id: Tag.where(name: params[:tag]).select(:id)).select(:book_id))
    end

    params[:q].to_s.gsub(/[[:cntrl:]]/, " ").to_enum(:scan, /[^[:space:]]+/).take(10).reduce(books) do |scope, word|
      if word.length >= 3
        term = %("#{word.gsub('"', '""')}")
        scope.where("books.id IN (SELECT rowid FROM books_fts WHERE books_fts MATCH ?)", term)
      else
        pattern = "%#{Book.sanitize_sql_like(word, '!')}%"
        scope.where(<<~SQL, pattern: pattern)
          books.title LIKE :pattern ESCAPE '!' OR books.subtitle LIKE :pattern ESCAPE '!'
          OR books.publisher LIKE :pattern ESCAPE '!' OR books.memo LIKE :pattern ESCAPE '!'
          OR EXISTS (
            SELECT 1 FROM authorships JOIN authors ON authors.id = authorships.author_id
            WHERE authorships.book_id = books.id AND authors.name LIKE :pattern ESCAPE '!'
          )
        SQL
      end
    end
  end
end
