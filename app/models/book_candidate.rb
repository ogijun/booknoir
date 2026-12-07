BookCandidate = Data.define(
  :title, :subtitle, :volume, :authors, :publisher, :published_text, :published_on,
  :pages, :description, :binding, :isbn13, :isbn10, :source, :url, :attribution, :payload
) do
  def self.publication_date(text)
    value = text.to_s.tr("./", "-")
    return Date.iso8601(value) if value.match?(/\A\d{4}-\d{2}-\d{2}\z/)
    Date.strptime(value, "%Y%m%d") if value.match?(/\A\d{8}\z/)
  rescue Date::Error
    nil
  end
end
