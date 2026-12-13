require "zlib"

PublicEntry = Data.define(:title, :subtitle, :volume, :authors, :publisher, :publication_date, :isbn, :note, :sources, :cover_color) do
  def self.from_item(item)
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

    new(
      title: book.title, subtitle: book.subtitle, volume: book.volume, authors: book.authors.map(&:name),
      publisher: book.publisher, publication_date: book.publication_label, isbn: book.isbn13,
      note: item.note, sources: sources, cover_color: cover_class(book.isbn13)
    )
  end

  def self.cover_class(isbn)
    "book-cover--hue-#{Zlib.crc32(isbn) % 12}"
  end
end

PublicEntry::Source = Data.define(:url, :attribution)
