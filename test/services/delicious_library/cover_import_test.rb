require "test_helper"
require "tmpdir"
require_relative "../../test_helpers/cover_test_helper"

class DeliciousCoverImportTest < ActiveSupport::TestCase
  include CoverTestHelper

  test "reads physical covers and imports once without replacing images" do
    Dir.mktmpdir do |directory|
      path = File.join(directory, "library.deliciouslibrary3")
      SQLite3::Database.new(path) do |db|
        db.execute_batch <<~SQL
          CREATE TABLE Z_PRIMARYKEY (Z_ENT INTEGER, Z_NAME TEXT);
          INSERT INTO Z_PRIMARYKEY VALUES (42, 'PhysicalMedium');
          CREATE TABLE ZCOVERIMAGEDATAHOLDER (Z_PK INTEGER, ZCOMPRESSEDIMAGEDATA BLOB);
          CREATE TABLE ZABSTRACTMEDIUM (Z_PK INTEGER, Z_ENT INTEGER, ZTYPE TEXT, ZISBN TEXT, ZEAN TEXT,
            ZCOVERIMAGEDATAHOLDER INTEGER, ZCOVERIMAGEISCUSTOM INTEGER, ZCOVERIMAGELARGEURLSTRING TEXT);
          INSERT INTO ZABSTRACTMEDIUM VALUES
            (0, 11, 'Book', '9784101010014', NULL, 1, 0, NULL),
            (1, 42, 'Book', '4101010013', NULL, 1, 1, NULL),
            (2, 42, 'Book', '9784088820958', NULL, 1, 0, 'https://example.org/cover.jpg'),
            (3, 42, 'Book', '9784000000086', NULL, 1, 0, NULL),
            (4, 42, 'Book', '9784101010021', NULL, NULL, 0, NULL);
        SQL
        db.execute("INSERT INTO ZCOVERIMAGEDATAHOLDER VALUES (1, ?)", [ SQLite3::Blob.new(cover_jpeg) ])
      end
      first = Book.create!(isbn13: "9784101010014", title: "自作")
      second = Book.create!(isbn13: "9784088820958", title: "外部")
      reader = DeliciousLibrary::Reader.new(path)
      assert_equal [ true, false, false, false ], reader.each_cover.map(&:custom)
      importer = DeliciousLibrary::CoverImporter.new(reader)
      assert_equal({ created: 2, existing: 0, missing_book: 1, missing_image: 1 }, importer.call)
      asset = first.reload.cover_asset
      assert asset.own?
      assert_not asset.public?
      assert_equal "own", first.cover_status
      assert_equal [ 400, 600 ], [ asset.width, asset.height ]
      assert asset.image.blob.variant_records.exists?
      assert second.reload.cover_asset.delicious_library?
      assert_equal "official", second.cover_status
      checksum = asset.image.blob.checksum
      assert_equal({ created: 0, existing: 2, missing_book: 1, missing_image: 1 }, importer.call)
      assert_equal checksum, first.reload.cover_asset.image.blob.checksum
    end
  end
end
