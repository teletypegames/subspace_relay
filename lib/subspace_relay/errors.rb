# frozen_string_literal: true

module SubspaceRelay
  # The base of every error the gem raises.
  class Error < StandardError
  end

  # An item could not be built: a required field is empty or a time is
  # unreadable.
  class InvalidItem < Error
  end

  # A feed could not be fetched: network error, HTTP status other than 200
  # or 304, a body over the size limit, too many redirects, or an address
  # that is not http or https.
  class FetchError < Error
  end

  # A fetched body is not a feed: not XML, or XML of another kind.
  class Unreadable < Error
  end

  # The configuration is wrong: an unknown store, a duplicate source key, a
  # stream that names no known kind.
  class ConfigurationError < Error
  end
end
