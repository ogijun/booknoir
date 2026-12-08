module Openbd
  module_function

  def lookup(isbn13)
    url = "https://api.openbd.jp/v1/get?#{URI.encode_www_form(isbn: isbn13)}"
    body = BibliographicHttp.get(url)
    return unless body

    records = JSON.parse(body)
    return unless records.is_a?(Array)

    record = hash(records.first)
    summary = hash(record["summary"])
    return unless summary["isbn"] == isbn13 && text(summary["title"])

    onix = hash(record["onix"])
    detail = hash(onix["DescriptiveDetail"])
    title = entries(hash(detail["TitleDetail"])["TitleElement"]).find { |element| text(element["Subtitle"]) }
    contributors = entries(detail["Contributor"]).each_with_object({}) do |person, names|
      field = person["PersonName"] || person["CorporateName"]
      name = AuthorName.normalize(text(field))
      names[name] = AuthorName.normalize(hash(field)["collationkey"]).presence if name.present?
    end
    extent = entries(detail["Extent"]).find { |entry| entry["ExtentUnit"] == "03" }
    texts = entries(hash(onix["CollateralDetail"])["TextContent"])
    description = texts.find { |entry| entry["TextType"] == "03" } || texts.find { |entry| entry["TextType"] == "02" }
    date = text(summary["pubdate"])

    BookCandidate.new(
      title: text(summary["title"]), subtitle: text(title&.dig("Subtitle")), volume: text(summary["volume"]),
      authors: contributors.keys.presence || Array(AuthorName.normalize(text(summary["author"])).presence),
      author_readings: contributors.compact, publisher: text(summary["publisher"]),
      published_text: date, published_on: BookCandidate.publication_date(date),
      pages: Integer(extent&.dig("ExtentValue"), exception: false), description: text(description&.dig("Text")),
      binding: text(detail["ProductFormDescription"]) || Array(detail["ProductFormDetail"]).grep(String).join("、").presence,
      isbn13: isbn13, isbn10: Isbn.to_isbn10(isbn13), source: "openbd", url: url, attribution: "openBD", payload: record
    )
  rescue JSON::ParserError
    nil
  end

  def hash(value)
    value.is_a?(Hash) ? value : {}
  end

  def entries(value)
    value.is_a?(Hash) ? [ value ] : Array(value).grep(Hash)
  end

  def text(value)
    value = value["content"] if value.is_a?(Hash)
    value.presence if value.is_a?(String)
  end
end
