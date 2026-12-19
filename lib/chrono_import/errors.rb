# frozen_string_literal: true

module ChronoImport
  class Error < StandardError; end

  # No parser recognizes the file.
  class UnsupportedFormatError < Error; end

  # The format was recognized, but the file couldn't be read.
  class ParseError < Error; end

  # The file is over one of the Limits. A ParseError so callers that only
  # want "this file didn't import" need a single rescue.
  class LimitExceededError < ParseError; end
end
