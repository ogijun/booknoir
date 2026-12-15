module DeliciousLibrary
  class Importer
    TITLE_SAMPLE_SIZE = 5

    def initialize(reader)
      @reader = reader
    end

    def call
      counts = { created: 0, existing: 0, missing_isbn: 0 }
      missing_isbn_titles = []
      Book.transaction do
        @reader.each do |entry|
          unless entry.isbn13
            counts[:missing_isbn] += 1
            title = entry.attributes[:title]
            missing_isbn_titles << title if title && missing_isbn_titles.size < TITLE_SAMPLE_SIZE
            next
          end

          book = Book.find_by(isbn13: entry.isbn13)
          if book
            counts[:existing] += 1
          else
            book = create_book!(entry)
            counts[:created] += 1
          end

          add_shelves!(book, entry.shelves)
        end
        shelves
      end
      counts.merge(excluded: @reader.excluded_count, missing_isbn_titles: missing_isbn_titles)
    ensure
      @shelves = nil
    end

    private

    def create_book!(entry)
      book = Book.create!(**entry.attributes, isbn13: entry.isbn13, isbn10: Isbn.to_isbn10(entry.isbn13))
      book.replace_authors!(entry.authors.join("\n"))
      book.source_records.create!(
        source: :delicious_library, attribution: "Delicious Library 3 から取り込み", fetched_at: Time.current,
        payload: entry.attributes.except(:location, :memo, :acquired_on, :status).compact.merge(isbn13: entry.isbn13, authors: entry.authors)
      )
      book
    end

    def shelves
      @shelves ||= @reader.shelf_names.index_with do |name|
        Shelf.find_or_create_by!(name: name)
      end
    end

    def add_shelves!(book, names)
      return if names.empty?

      ids = book.shelvings.pluck(:shelf_id)
      names.each do |name|
        shelf = shelves.fetch(name)
        next if ids.include?(shelf.id)

        book.shelvings.create!(shelf: shelf, position: shelf.shelvings.maximum(:position).to_i + 1)
      end
    end
  end
end
