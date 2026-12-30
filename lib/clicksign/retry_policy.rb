# frozen_string_literal: true

module Clicksign
  module RetryPolicy
    NON_IDEMPOTENT_METHODS = %w[POST PATCH].freeze

    # Failures raised while opening the connection: the request never left.
    NOT_SENT_ERRORS = [Net::OpenTimeout, Errno::ECONNREFUSED].freeze

    module_function

    # A POST or PATCH that may already have been applied is not sent again.
    def safe?(request, error)
      return true unless NON_IDEMPOTENT_METHODS.include?(request.method)

      error.is_a?(RateLimitError) ||
        NOT_SENT_ERRORS.any? { |klass| error.cause.is_a?(klass) }
    end
  end
end
