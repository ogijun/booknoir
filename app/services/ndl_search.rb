module NdlSearch
  NS = {
    "dc" => "http://purl.org/dc/elements/1.1/",
    "dcndl" => "http://ndl.go.jp/dcndl/terms/",
    "xsi" => "http://www.w3.org/2001/XMLSchema-instance",
    "dcterms" => "http://purl.org/dc/terms/"
  }.freeze

  module_function

  def lookup(isbn13)
    url = "https://ndlsearch.ndl.go.jp/api/opensearch?#{URI.encode_www_form(isbn: isbn13)}"
    body = BibliographicHttp.get(url)
    return unless body

    document = Nokogiri::XML(body) { |config| config.strict.nonet }
    item = document.xpath("/rss/channel/item").filter_map do |entry|
      identifiers = entry.xpath("dc:identifier", NS).select { |identifier| Isbn.from_input(identifier.text) == isbn13 }
      next if identifiers.empty? || value(entry, "dc:title").blank?

      explicit = identifiers.any? { |identifier| identifier.attribute_with_ns("type", NS.fetch("xsi"))&.value == "dcndl:ISBN13" }
      fields = [ "dc:creator", "dc:publisher", "dcterms:issued | dc:date", "dcterms:extent | dc:extent", "dc:description" ]
      [ [ explicit ? 1 : 0, fields.count { |path| value(entry, path).present? } ], entry ]
    end.max_by(&:first)&.last
    return unless item

    date = value(item, "dcterms:issued") || value(item, "dc:date")
    extent = value(item, "dcterms:extent") || value(item, "dc:extent")
    authors = item.xpath("dc:creator", NS).map { |creator| AuthorName.normalize(creator.text) }
    readings = item.xpath("dcndl:creatorTranscription", NS).map { |creator| AuthorName.normalize(creator.text) }
    author_readings = authors.length == readings.length ? authors.zip(readings).to_h : {}
    BookCandidate.new(
      title: value(item, "dc:title"), subtitle: nil, volume: nil,
      authors: authors.reject(&:blank?), author_readings: author_readings,
      publisher: value(item, "dc:publisher"), published_text: date,
      published_on: BookCandidate.publication_date(date), pages: extent&.match(/(\d+)\s*(?:p\b|ページ)/i)&.[](1)&.to_i,
      description: value(item, "dc:description"), binding: nil,
      isbn13: isbn13, isbn10: Isbn.to_isbn10(isbn13), source: "ndl", url: value(item, "link") || url,
      attribution: "国立国会図書館サーチ", payload: { "xml" => item.to_xml }
    )
  rescue Nokogiri::XML::SyntaxError
    nil
  end

  def value(item, path)
    item.at_xpath(path, NS)&.text&.strip.presence
  end
end
