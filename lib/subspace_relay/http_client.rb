# frozen_string_literal: true

require "net/http"
require "openssl"
require "uri"

module SubspaceRelay
  # Fetches feeds over HTTP(S) with hard limits: a deadline per request, a
  # body size cap, a bounded number of redirects, and only +http+ and
  # +https+ addresses. Sends the validators of the previous fetch, so an
  # unchanged feed costs a 304.
  class HttpClient
    # What a fetch returned.
    #
    # [status]        the HTTP status, 200 or 304
    # [body]          the body bytes (empty on 304)
    # [etag]          the +ETag+ header or +nil+
    # [last_modified] the +Last-Modified+ header or +nil+
    # [url]           the address the body finally came from
    Response = Data.define(:status, :body, :etag, :last_modified, :url) do
      # Whether the server said the feed has not changed.
      def not_modified? = status == 304
    end

    # The +Accept+ header sent with every request.
    ACCEPT = "application/atom+xml, application/rss+xml, application/xml;q=0.9, text/xml;q=0.8, */*;q=0.5"

    # The limits of this client: +max_bytes+ of body, +redirects+ hops,
    # +timeout+ seconds per open and per read, and the +User-Agent+.
    attr_reader :max_bytes, :redirects, :timeout, :user_agent

    # A client with the given limits; the defaults suit feeds.
    def initialize(user_agent: "SubspaceRelay/#{VERSION}", max_bytes: 4 * 1024 * 1024, redirects: 4, timeout: 15)
      @user_agent = user_agent
      @max_bytes = max_bytes
      @redirects = redirects
      @timeout = timeout
    end

    # GETs +url+, sending +etag+ and +last_modified+ as conditional headers
    # when given. Returns a Response (status 200 or 304). Raises
    # SubspaceRelay::FetchError on any network failure, other status, body
    # over #max_bytes, too many redirects or a non-HTTP address.
    def get(url, etag: nil, last_modified: nil)
      uri = parse(url)
      (redirects + 1).times do
        response = request(uri, etag, last_modified)
        return response unless response.is_a?(URI)

        uri = response
      end
      raise FetchError, "too many redirects: #{url}"
    end

    private

    def parse(url)
      uri = URI.parse(url.to_s)
      raise FetchError, "not an http(s) address: #{url}" unless %w[http https].include?(uri.scheme) && uri.host

      uri
    rescue URI::InvalidURIError
      raise FetchError, "not an address: #{url}"
    end

    def request(uri, etag, last_modified)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                      open_timeout: timeout, read_timeout: timeout) do |http|
        http.request(build(uri, etag, last_modified)) { |response| return handle(uri, response) }
      end
    rescue IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError, Net::HTTPBadResponse => e
      raise FetchError, "#{uri}: #{e.class}: #{e.message}"
    end

    def build(uri, etag, last_modified)
      Net::HTTP::Get.new(uri).tap do |get|
        get["User-Agent"] = user_agent
        get["Accept"] = ACCEPT
        get["If-None-Match"] = etag if etag
        get["If-Modified-Since"] = last_modified if last_modified
      end
    end

    def handle(uri, response)
      case response
      when Net::HTTPNotModified then answer(uri, response, "", 304)
      when Net::HTTPOK then answer(uri, response, read(uri, response), 200)
      when Net::HTTPRedirection then parse(URI.join(uri.to_s, response["location"].to_s).to_s)
      else raise FetchError, "#{uri}: HTTP #{response.code}"
      end
    end

    def answer(uri, response, body, status)
      Response.new(status: status, body: body, etag: response["etag"],
                   last_modified: response["last-modified"], url: uri.to_s)
    end

    def read(uri, response)
      body = +""
      response.read_body do |chunk|
        body << chunk
        raise FetchError, "#{uri}: body over #{max_bytes} bytes" if body.bytesize > max_bytes
      end
      body
    end
  end
end
