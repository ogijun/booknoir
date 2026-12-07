module NdlSearch
  NS = {
    "dc" => "http://purl.org/dc/elements/1.1/",
    "dcterms" => "http://purl.org/dc/terms/"
  }.freeze

  module_function

  def lookup(isbn13)
    url = "https://ndlsearch.ndl.go.jp/api/opensearch?#{URI.encode_www_form(isbn: isbn13)}"
    body = BibliographicHttp.get(url)
    return unless body

    document = Nokogiri::XML(body) { |config| config.strict.nonet }
    item = document.xpath("/rss/channel/item").find do |entry|
      entry.xpath("dc:identifier", NS).any? { |identifier| Isbn.from_input(identifier.text) == isbn13 } &&
        value(entry, "dc:title").present?
    end
    return unless item

    date = value(item, "dcterms:issued") || value(item, "dc:date")
    extent = value(item, "dcterms:extent") || value(item, "dc:extent")
    BookCandidate.new(
      title: value(item, "dc:title"), subtitle: nil, volume: nil,
      authors: item.xpath("dc:creator", NS).map { |creator| creator.text.strip }.reject(&:blank?),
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
