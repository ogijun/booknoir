require "zlib"

PublicEntry = Data.define(:title, :subtitle, :volume, :authors, :publisher, :publication_date, :isbn, :note, :sources, :cover_color, :cover_url, :cover_width, :cover_height) do
  def self.from_item(item, preview: false)
    book = item.book
    sources = book.source_records.filter_map do |source|
      next if source.manual?

      uri = URI.parse(source.url.to_s)
      next unless uri.is_a?(URI::HTTP) && uri.host.present?

      uri.password = nil
      uri.user = nil
      PublicEntry::Source.new(url: uri.to_s, attribution: source.attribution)
    rescue URI::InvalidURIError
      nil
    end

    asset = book.cover_asset
    public_cover = asset if asset&.publicly_visible?
    if public_cover
      helpers = Rails.application.routes.url_helpers
      version = public_cover.image.blob.checksum
      cover_url = if preview
        helpers.preview_cover_path(item.publication_id, item.id, v: version)
      else
        helpers.public_cover_path(item.publication.slug, item.id, v: version)
      end
    end

    new(
      title: book.title, subtitle: book.subtitle, volume: book.volume, authors: book.authors.map(&:name),
      publisher: book.publisher, publication_date: book.publication_label, isbn: book.isbn13,
      note: item.note, sources: sources, cover_color: cover_class(book.isbn13),
      cover_url: cover_url, cover_width: public_cover&.width, cover_height: public_cover&.height
    )
  end

  def self.cover_class(isbn)
    "book-cover--hue-#{Zlib.crc32(isbn) % 12}"
  end
end

PublicEntry::Source = Data.define(:url, :attribution)
