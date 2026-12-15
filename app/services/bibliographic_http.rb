require "net/http"
require "timeout"

module BibliographicHttp
  MAX_BODY_BYTES = 1024 * 1024
  TOTAL_TIMEOUT = 8
  BodyTooLarge = Class.new(StandardError)
  RetryableStatus = Class.new(StandardError)

  module_function

  def get(url, timeout: TOTAL_TIMEOUT, retries: 0)
    remaining = retries
    begin
      fetch(URI(url), timeout)
    rescue RetryableStatus
      return if remaining.zero?

      sleep(0.25 * (2 ** (retries - remaining)))
      remaining -= 1
      retry
    end
  rescue BodyTooLarge, IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError, Net::HTTPBadResponse, Net::HTTPHeaderSyntaxError, Net::ProtocolError
    nil
  end

  def fetch(uri, timeout)
    Timeout.timeout(timeout, Timeout::Error) do
      Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 3, read_timeout: 3, max_retries: 0) do |http|
        request = Net::HTTP::Get.new(uri.request_uri, {
          "User-Agent" => "booknoir/1.0 (https://github.com/ogijun/booknoir)",
          "Accept-Encoding" => "identity"
        })
        body = String.new(encoding: Encoding::BINARY)
        http.request(request) do |response|
          raise RetryableStatus if response.code == "429" || response.is_a?(Net::HTTPServerError)
          return unless response.is_a?(Net::HTTPSuccess)
          raise BodyTooLarge if response.content_length.to_i > MAX_BODY_BYTES

          response.read_body do |chunk|
            raise BodyTooLarge if body.bytesize + chunk.bytesize > MAX_BODY_BYTES
            body << chunk.b
          end
        end
        body
      end
    end
  end
  private_class_method :fetch
end
