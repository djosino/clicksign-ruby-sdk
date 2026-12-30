# frozen_string_literal: true

module Clicksign
  module PathSegment
    module_function

    # Dot segments survive percent-encoding and can be normalised away by servers
    # and proxies, so they are rejected instead of encoded.
    def encode(value)
      segment = value.to_s
      if ['', '.', '..'].include?(segment)
        raise ArgumentError, "invalid resource id: #{value.inspect}"
      end

      URI.encode_www_form_component(segment).gsub('+', '%20')
    end
  end
end
