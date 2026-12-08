module LookupProvenance
  PURPOSE = :book_registration

  module_function

  def sign(candidate)
    verifier.generate(
      candidate.to_h.slice(:isbn13, :source, :url, :attribution, :payload, :author_readings).merge(fetched_at: Time.current.iso8601),
      purpose: PURPOSE, expires_in: 1.hour
    )
  end

  def verify(token)
    verifier.verified(token, purpose: PURPOSE)&.symbolize_keys
  end

  def verifier
    Rails.application.message_verifier(:book_lookup)
  end
end
