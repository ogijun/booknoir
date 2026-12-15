module OpenbdEnrichment
  BATCH_SIZE = 20
  FIELDS = %i[subtitle volume publisher published_text published_on pages description binding].freeze

  def self.call(interval: 1)
    counts = { enriched: 0, unchanged: 0, failed: 0 }
    imported = Book.where(id: SourceRecord.delicious_library.select(:book_id))
    imported.find_in_batches(batch_size: BATCH_SIZE) do |books|
      enrich_batch(books, counts, interval)
    end
    counts
  end

  def self.enrich_batch(books, counts, interval)
    sleep interval if interval.positive?
    candidates = Openbd.lookup_many(books.map(&:isbn13), retries: 2)
    if candidates
      books.each { |book| enrich_book(book, candidates[book.isbn13], counts) }
    elsif books.one?
      counts[:failed] += 1
      Rails.logger.warn("openBD lookup failed for ISBN #{books.first.isbn13}")
    else
      mid = books.size / 2
      enrich_batch(books.take(mid), counts, interval)
      enrich_batch(books.drop(mid), counts, interval)
    end
  end

  def self.enrich_book(book, candidate, counts)
    counts[candidate && fill_blanks(book, candidate) ? :enriched : :unchanged] += 1
  rescue ActiveRecord::ActiveRecordError => error
    counts[:failed] += 1
    Rails.logger.warn("openBD could not save ISBN #{book.isbn13} (#{error.class})")
  end

  def self.fill_blanks(book, candidate)
    book.with_lock(requires_new: true) do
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
  private_class_method :enrich_batch, :enrich_book, :fill_blanks
end
