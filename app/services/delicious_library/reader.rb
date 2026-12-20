require "sqlite3"
require "date"

module DeliciousLibrary
  class Reader
    ImportedBook = Data.define(:isbn13, :attributes, :authors, :shelves)
    ImportedCover = Data.define(:isbn13, :bytes, :custom, :url)
    EPOCH = Time.utc(2001)

    attr_reader :excluded_count, :shelf_names

    def initialize(path)
      @path = path
    end

    def each
      return enum_for(__method__) unless block_given?

      SQLite3::Database.new(@path, readonly: true, results_as_hash: true) do |db|
        db.transaction(:deferred) do
          physical_medium = physical_medium_id(db)

          @excluded_count = db.get_first_value(
            "SELECT count(*) FROM ZABSTRACTMEDIUM WHERE Z_ENT = ? AND ZTYPE IS NOT 'Book'", [ physical_medium ]
          )
          shelves = db.execute(<<~SQL).to_h { |row| [ row["Z_PK"], row["ZNAME"].to_s.strip ] }
            SELECT Z_PK, ZNAME FROM ZSHELF
            WHERE Z_ENT = (SELECT Z_ENT FROM Z_PRIMARYKEY WHERE Z_NAME = 'YourShelf')
            ORDER BY ZORDER, Z_PK
          SQL
          @shelf_names = shelves.values.reject(&:blank?).uniq
          memberships = db.execute("SELECT Z_3INCLUDEDMEDIA, Z_29INCLUDEDSHELVES FROM Z_3INCLUDEDSHELVES")
            .group_by { |row| row["Z_3INCLUDEDMEDIA"] }

          db.prepare(<<~SQL) do |statement|
            SELECT Z_PK, ZISBN, ZEAN, ZTITLE, ZSUBTITLE, ZCREATORSCOMPOSITESTRING, ZPUBLISHERSCOMPOSITESTRING,
              ZPUBLISHDATE, ZPAGES, ZFORMATSINGULARSTRING, ZPURCHASEDATE, ZLOCATIONSINGULARSTRING, ZNOTES, ZLOAN
            FROM ZABSTRACTMEDIUM WHERE Z_ENT = ? AND ZTYPE = 'Book' ORDER BY Z_PK
          SQL
            statement.execute(physical_medium).each do |row|
              names = memberships.fetch(row["Z_PK"], []).filter_map { |member| shelves[member["Z_29INCLUDEDSHELVES"]].presence }
              yield build_book(row, names.uniq)
            end
          end
        end
      end
    end

    def each_cover
      return enum_for(__method__) unless block_given?

      SQLite3::Database.new(@path, readonly: true, results_as_hash: true) do |db|
        db.transaction(:deferred) do
          db.prepare(<<~SQL) do |statement|
            SELECT m.ZISBN, m.ZEAN, m.ZCOVERIMAGEISCUSTOM, m.ZCOVERIMAGELARGEURLSTRING, h.ZCOMPRESSEDIMAGEDATA
            FROM ZABSTRACTMEDIUM m
            LEFT JOIN ZCOVERIMAGEDATAHOLDER h ON h.Z_PK = m.ZCOVERIMAGEDATAHOLDER
            WHERE m.Z_ENT = ? AND m.ZTYPE = 'Book'
            ORDER BY COALESCE(m.ZCOVERIMAGEISCUSTOM, 0) DESC, m.Z_PK
          SQL
            statement.execute(physical_medium_id(db)).each do |row|
              yield ImportedCover.new(
                isbn13: isbn_for(row), bytes: row["ZCOMPRESSEDIMAGEDATA"],
                custom: row["ZCOVERIMAGEISCUSTOM"].to_i == 1, url: row["ZCOVERIMAGELARGEURLSTRING"]
              )
            end
          end
        end
      end
    end

    private

    def physical_medium_id(db)
      db.get_first_value("SELECT Z_ENT FROM Z_PRIMARYKEY WHERE Z_NAME = 'PhysicalMedium'") ||
        raise(ArgumentError, "Delicious Library database has no PhysicalMedium entity")
    end

    def isbn_for(row)
      Isbn.from_input(row["ZISBN"]) || Isbn.from_input(row["ZEAN"].to_s.strip[/\A97[89]\d{10}\z/])
    end

    def build_book(row, shelves)
      isbn = isbn_for(row)
      authors = lines(row["ZCREATORSCOMPOSITESTRING"])
      if authors.any? { |name| name.match?(/[\p{Han}\p{Hiragana}\p{Katakana}]/) }
        authors = authors.reject { |name| name.match?(/\A[\p{Latin}\p{Common}\p{Inherited}]+\z/) }
      end

      ImportedBook.new(isbn13: isbn, authors: authors, shelves: shelves, attributes: {
        title: row["ZTITLE"].to_s.strip.presence || isbn,
        subtitle: row["ZSUBTITLE"].presence,
        publisher: lines(row["ZPUBLISHERSCOMPOSITESTRING"]).first,
        published_on: date(row["ZPUBLISHDATE"]),
        pages: row["ZPAGES"].to_i.positive? ? row["ZPAGES"].to_i : nil,
        binding: row["ZFORMATSINGULARSTRING"].presence,
        acquired_on: date(row["ZPURCHASEDATE"]),
        location: row["ZLOCATIONSINGULARSTRING"].presence,
        memo: row["ZNOTES"].presence,
        status: row["ZLOAN"].to_i.positive? ? "lent" : "owned"
      })
    end

    def lines(value)
      value.to_s.split(/[\r\n]+/).map(&:strip).reject(&:empty?)
    end

    def date(seconds)
      (EPOCH + seconds).to_date if seconds.is_a?(Numeric) && seconds.finite?
    end
  end
end
