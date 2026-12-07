module Openbd
  module_function

  def lookup(isbn13)
    url = "https://api.openbd.jp/v1/get?#{URI.encode_www_form(isbn: isbn13)}"
    body = BibliographicHttp.get(url)
    return unless body

    records = JSON.parse(body)
    return unless records.is_a?(Array)

    record = records.first
    summary = record&.fetch("summary", nil)
    return unless summary && summary["isbn"] == isbn13 && summary["title"].present?

    onix = record.fetch("onix", {})
    detail = onix.fetch("DescriptiveDetail", {})
    title = detail.fetch("TitleDetail", {}).fetch("TitleElement", {})
    contributors = Array(detail["Contributor"]).filter_map do |person|
      person.dig("PersonName", "content").presence || person.dig("CorporateName", "content").presence
    end
    extent = Array(detail["Extent"]).find { |entry| entry["ExtentUnit"] == "03" }
    texts = Array(onix.fetch("CollateralDetail", {})["TextContent"])
    description = texts.find { |entry| entry["TextType"] == "03" } || texts.find { |entry| entry["TextType"] == "02" }

    BookCandidate.new(
      title: summary["title"], subtitle: title["Subtitle"].presence, volume: summary["volume"].presence,
      authors: contributors.presence || Array(summary["author"].presence), publisher: summary["publisher"].presence,
      published_text: summary["pubdate"].presence, published_on: BookCandidate.publication_date(summary["pubdate"]),
      pages: Integer(extent&.fetch("ExtentValue", nil), exception: false), description: description&.fetch("Text", nil),
      binding: detail["ProductFormDescription"].presence || Array(detail["ProductFormDetail"]).join("、").presence,
      isbn13: isbn13, isbn10: Isbn.to_isbn10(isbn13), source: "openbd", url: url, attribution: "openBD", payload: record
    )
  rescue JSON::ParserError, TypeError, NoMethodError
    nil
  end
end
