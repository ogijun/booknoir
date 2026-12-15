require "test_helper"
require "tmpdir"

class DeliciousImportTest < ActiveSupport::TestCase
  setup do
    @directory = Dir.mktmpdir
    @path = File.join(@directory, "library.deliciouslibrary3")
    SQLite3::Database.new(@path) do |db|
      db.execute_batch <<~SQL
        CREATE TABLE ZABSTRACTMEDIUM (Z_PK INTEGER PRIMARY KEY, ZTYPE TEXT, ZISBN TEXT, ZEAN TEXT,
          ZTITLE TEXT, ZSUBTITLE TEXT, ZCREATORSCOMPOSITESTRING TEXT, ZPUBLISHERSCOMPOSITESTRING TEXT,
          ZPUBLISHDATE REAL, ZPAGES INTEGER, ZFORMATSINGULARSTRING TEXT, ZPURCHASEDATE REAL,
          ZLOCATIONSINGULARSTRING TEXT, ZNOTES TEXT, ZLOAN INTEGER);
        CREATE TABLE Z_PRIMARYKEY (Z_ENT INTEGER, Z_NAME TEXT);
        CREATE TABLE ZSHELF (Z_PK INTEGER, Z_ENT INTEGER, ZNAME TEXT, ZORDER INTEGER);
        CREATE TABLE Z_3INCLUDEDSHELVES (Z_3INCLUDEDMEDIA INTEGER, Z_29INCLUDEDSHELVES INTEGER);
        INSERT INTO Z_PRIMARYKEY VALUES (29, 'YourShelf');
        INSERT INTO ZSHELF VALUES (1, 29, '文庫', 0), (2, 28, 'スマート', 1);
        INSERT INTO Z_3INCLUDEDSHELVES VALUES (1, 1), (1, 2), (2, 1);
        INSERT INTO ZABSTRACTMEDIUM VALUES
          (1, 'Book', NULL, '9784101010014', '猫', '副題', '夏目漱石' || char(10) || 'Soseki Natsume',
          '新潮社' || char(10) || 'その他', 0, 123, '文庫', 86400, '自宅', '非公開', 10),
          (2, 'Book', '4088820959', NULL, '上書き不可', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
          (3, 'Book', NULL, '4910000000000', '対象外', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL),
          (4, 'Movie', NULL, NULL, '映画', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL);
        ALTER TABLE ZABSTRACTMEDIUM ADD COLUMN Z_ENT INTEGER DEFAULT 42;
        INSERT INTO Z_PRIMARYKEY VALUES (42, 'PhysicalMedium'), (11, 'RatingHolderMedium');
        INSERT INTO ZABSTRACTMEDIUM (Z_PK, Z_ENT, ZTYPE, ZISBN, ZTITLE) VALUES
          (0, 11, 'Book', '9784101010014', '評価用の写し'), (5, 11, 'Movie', NULL, '映画の写し');
      SQL
    end
  end

  teardown { FileUtils.remove_entry(@directory) }

  test "reader maps Core Data dates and user shelves" do
    reader = DeliciousLibrary::Reader.new(@path)
    books = reader.each.to_a
    assert_equal [ "9784101010014", "9784088820958", nil ], books.map(&:isbn13)
    book = books.first
    assert_equal "9784101010014", book.isbn13
    assert_equal [ "夏目漱石" ], book.authors
    assert_equal [ "文庫" ], book.shelves
    assert_equal Date.new(2001, 1, 1), book.attributes[:published_on]
    assert_equal Date.new(2001, 1, 2), book.attributes[:acquired_on]
    assert_equal "新潮社", book.attributes[:publisher]
    assert_equal "lent", book.attributes[:status]
    assert_equal 1, reader.excluded_count
  end

  test "imports once, adds memberships to existing books and never overwrites them" do
    existing = Book.create!(isbn13: "9784088820958", title: "既存", memo: "手入力")
    importer = DeliciousLibrary::Importer.new(DeliciousLibrary::Reader.new(@path))
    assert_equal({ created: 1, existing: 1, missing_isbn: 1, excluded: 1, missing_isbn_titles: [ "対象外" ] }, importer.call)
    assert_equal({ created: 0, existing: 2, missing_isbn: 1, excluded: 1, missing_isbn_titles: [ "対象外" ] }, importer.call)
    book = Book.find_by!(isbn13: "9784101010014")
    assert_equal "lent", book.status
    assert_equal "非公開", book.memo
    assert_equal [ "文庫" ], existing.shelves.pluck(:name)
    assert_equal "既存", existing.reload.title
    assert_equal "手入力", existing.memo
    assert_equal "delicious_library", book.source_records.sole.source
    assert_equal [ "夏目漱石" ], book.authors.pluck(:name)
  end
end
