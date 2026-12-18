# frozen_string_literal: true

module ChronoImport
  # Blank checks that count Unicode whitespace (a non-breaking space, say) as
  # blank, which String#strip does not.
  module Text
    module_function

    def blank?(value) = value.nil? || value.match?(/\A[[:space:]]*\z/)

    def presence(value) = blank?(value) ? nil : value
  end
end
