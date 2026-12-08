require "digest"

module LookupProvenance
  PURPOSE = :book_registration
  MAX_PAYLOAD_BYTES = 32.kilobytes

  module_function

  def sign(candidate)
    verifier.generate(
      candidate.to_h.slice(:isbn13, :source, :url, :attribution, :author_readings).merge(
        payload: bounded_payload(candidate), fetched_at: Time.current.iso8601
      ),
      purpose: PURPOSE, expires_in: 1.hour
    )
  end

  def bounded_payload(candidate)
    json = candidate.payload.to_json
    return candidate.payload if json.bytesize <= MAX_PAYLOAD_BYTES

    {
      "truncated" => true,
      "title" => candidate.title.to_s.byteslice(0, 512).scrub,
      "original_bytes" => json.bytesize,
      "sha256" => Digest::SHA256.hexdigest(json)
    }
  end

  def verify(token)
    verifier.verified(token, purpose: PURPOSE)&.symbolize_keys
  end

  def verifier
    Rails.application.message_verifier(:book_lookup)
  end
end
