require "net/http"

module BibliographicHttp
  module_function

  def get(url)
    uri = URI(url)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 3, read_timeout: 3, max_retries: 0) do |http|
      http.get(uri.request_uri, "User-Agent" => "booknoir/1.0 (https://github.com/ogijun/booknoir)")
    end
    response.body if response.is_a?(Net::HTTPSuccess)
  rescue IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError, Net::HTTPBadResponse, Net::ProtocolError
    nil
  end
end
