module Isbn
  module_function

  def from_input(text)
    raw = text.to_s.unicode_normalize(:nfkc).strip
    return nil if raw.empty?

    candidate = raw.sub(/\AISBN(?:\s*[-‐‑‒–—−]\s*(?:10|13))?\s*[:：]?/i, "").gsub(/[\p{Pd}\p{Z}\sー−]/, "")
    to_isbn13(candidate)
  end

  def to_isbn13(candidate)
    code = candidate.to_s.upcase
    if code.match?(/\A97[89]\d{10}\z/)
      code if check13(code[0, 12]) == code[12].to_i
    elsif code.match?(/\A\d{9}[\dX]\z/) && check10(code[0, 9]) == (code[9] == "X" ? 10 : code[9].to_i)
      body = "978#{code[0, 9]}"
      "#{body}#{check13(body)}"
    end
  end

  def to_isbn10(isbn13)
    return unless isbn13.start_with?("978")

    body = isbn13[3, 9]
    digit = check10(body)
    "#{body}#{digit == 10 ? "X" : digit}"
  end

  def check13(digits12)
    sum = digits12.chars.each_with_index.sum { |c, i| c.to_i * (i.even? ? 1 : 3) }
    (10 - sum % 10) % 10
  end

  def check10(digits9)
    sum = digits9.chars.each_with_index.sum { |c, i| c.to_i * (10 - i) }
    (11 - sum % 11) % 11
  end
end
