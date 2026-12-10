class CreateBookSearchIndex < ActiveRecord::Migration[8.1]
  COLUMNS = [ "title", "subtitle", "authors", "publisher", "memo", "tokenize='trigram'" ].freeze

  def up
    create_virtual_table :books_fts, :fts5, COLUMNS
    execute <<~SQL
      INSERT INTO books_fts(rowid, title, subtitle, authors, publisher, memo)
      SELECT books.id, books.title, books.subtitle, (
        SELECT group_concat(authors.name, ' ' ORDER BY authorships.position)
        FROM authorships JOIN authors ON authors.id = authorships.author_id
        WHERE authorships.book_id = books.id
      ), books.publisher, books.memo
      FROM books
    SQL
  end

  def down
    drop_virtual_table :books_fts, :fts5, COLUMNS
  end
end
