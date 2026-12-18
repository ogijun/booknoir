require "vips"

module CoverTestHelper
  def cover_jpeg
    Vips::Image.black(400, 600, bands: 3).write_to_buffer(".jpg")
  end

  def attach_cover(book, kind: :own, public: false)
    CoverAsset.create!(
      book: book, kind: kind, public: public, width: 400, height: 600, attribution: "テスト用",
      image: { io: StringIO.new(cover_jpeg), filename: "cover.jpg", content_type: "image/jpeg" }
    )
  end
end
