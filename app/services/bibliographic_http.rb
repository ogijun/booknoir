require "net/http"
require "timeout"

module BibliographicHttp
  MAX_BODY_BYTES = 1024 * 1024
  TOTAL_TIMEOUT = 8
  BodyTooLarge = Class.new(StandardError)

  module_function

  def get(url, timeout: TOTAL_TIMEOUT)
    uri = URI(url)
    Timeout.timeout(timeout, Timeout::Error) do
      Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 3, read_timeout: 3, max_retries: 0) do |http|
        request = Net::HTTP::Get.new(uri.request_uri, {
          "User-Agent" => "booknoir/1.0 (https://github.com/ogijun/booknoir)",
          "Accept-Encoding" => "identity"
        })
        body = String.new(encoding: Encoding::BINARY)
        http.request(request) do |response|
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
  rescue BodyTooLarge, IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError, Net::HTTPBadResponse, Net::HTTPHeaderSyntaxError, Net::ProtocolError
    nil
  end
end
