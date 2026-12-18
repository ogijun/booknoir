require "vips"

module DeliciousLibrary
  class CoverImporter
    def initialize(reader)
      @reader = reader
    end

    def call
      counts = { created: 0, existing: 0, missing_book: 0, missing_image: 0 }
      @reader.each_cover do |entry|
        book = entry.isbn13 && Book.find_by(isbn13: entry.isbn13)
        result = if entry.bytes.blank?
          :missing_image
        elsif book.nil?
          :missing_book
        else
          import_cover(book, entry)
        end
        counts[result] += 1
      end
      counts
    end

    private

    def import_cover(book, entry)
      return :existing if book.cover_asset

      blob = nil
      created = false
      image = Vips::Image.new_from_buffer(entry.bytes, "", access: :sequential)
      blob = ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new(entry.bytes), filename: "cover.jpg", content_type: "image/jpeg",
        metadata: { analyzed: true, width: image.width, height: image.height }
      )
      blob.variant(CoverAsset::THUMB).processed

      book.with_lock do
        next if book.cover_asset

        book.create_cover_asset!(
          kind: entry.custom ? :own : :delicious_library, width: image.width, height: image.height,
          attribution: entry.custom ? "自分で設定した表紙（Delicious Library から取り込み）" : "Delicious Library が保存した画像（元は Amazon）",
          image: blob
        )
        created = true
      end
      created ? :created : :existing
    ensure
      blob&.purge unless created || blob&.attachments&.exists?
    end
  end
end
