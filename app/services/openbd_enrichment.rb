module OpenbdEnrichment
  BATCH_SIZE = 100
  FIELDS = %i[subtitle volume publisher published_text published_on pages description binding].freeze

  def self.call(interval: 1)
    counts = { enriched: 0, unchanged: 0, failed: 0 }
    imported = Book.where(id: SourceRecord.delicious_library.select(:book_id))
    imported.find_in_batches(batch_size: BATCH_SIZE).each_with_index do |books, index|
      sleep interval if index.positive? && interval.positive?
      candidates = Openbd.lookup_many(books.map(&:isbn13))
      unless candidates
        counts[:failed] += books.size
        next
      end

      books.each do |book|
        candidate = candidates[book.isbn13]
        counts[candidate && fill_blanks(book, candidate) ? :enriched : :unchanged] += 1
      end
    end
    counts
  end

  def self.fill_blanks(book, candidate)
    book.with_lock do
      attributes = candidate.to_h.slice(*FIELDS).select { |field, value| value.present? && book.public_send(field).blank? }
      attributes.delete(:pages) unless attributes[:pages].to_i.positive?
      book.update!(attributes) if attributes.any?
      add_authors = candidate.authors.any? && !book.authorships.exists?
      book.replace_authors!(candidate.authors.join("\n"), readings: candidate.author_readings) if add_authors
      next false unless attributes.any? || add_authors

      unless book.source_records.openbd.exists?
        book.source_records.create!(
          source: :openbd, url: candidate.url, attribution: candidate.attribution, fetched_at: Time.current,
          payload: LookupProvenance.bounded_payload(candidate)
        )
      end
      true
    end
  end
  private_class_method :fill_blanks
end
