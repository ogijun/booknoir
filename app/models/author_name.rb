module AuthorName
  CJK = /\A[\p{Han}\p{Hiragana}\p{Katakana}\p{Hangul}ー々・]+\z/

  def self.normalize(value)
    parts = value.to_s.unicode_normalize(:nfkc).gsub(/[[:space:]]+/, " ").strip.split(/ *, */)
    parts.pop if parts.length > 1 && parts.last.match?(/\A\d{4}(?: *[-–−] *(?:\d{4})?)?\z/)
    return parts.join if parts.length == 2 && parts.all? { |part| CJK.match?(part) }

    parts.join(", ")
  end
end
