# frozen_string_literal: true

require "subspace_relay"
require "tmpdir"

module FixtureHelpers
  def fixture(name) = File.read(File.join(__dir__, "fixtures", name))
end

class FakeHttp
  attr_reader :requests

  def initialize(responses)
    @responses = responses
    @requests = []
  end

  def get(url, etag: nil, last_modified: nil)
    @requests << { url: url, etag: etag, last_modified: last_modified }
    answer = @responses.fetch(url)
    answer = answer.call if answer.respond_to?(:call)
    raise answer if answer.is_a?(Exception)

    status, body, etag_out = answer
    SubspaceRelay::HttpClient::Response.new(status: status, body: body.to_s, etag: etag_out, last_modified: nil, url: url)
  end
end

RSpec.configure do |config|
  config.include FixtureHelpers
  config.disable_monkey_patching!
  config.order = :random
end
