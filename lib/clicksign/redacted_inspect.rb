# frozen_string_literal: true

module Clicksign
  # Keeps the token out of consoles, logs and error trackers that dump objects.
  module RedactedInspect
    def inspect
      attributes = instance_variables.map do |name|
        value = instance_variable_get(name)
        shown = name == :@api_key && value ? '[FILTERED]' : value.inspect
        "#{name}=#{shown}"
      end
      "#<#{self.class.name} #{attributes.join(', ')}>"
    end
  end
end
