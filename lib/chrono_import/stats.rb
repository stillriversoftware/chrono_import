# frozen_string_literal: true

require "bigdecimal"
require "bigdecimal/util"

module ChronoImport
  # The string statistics handloaders describe a load by: average, sample
  # standard deviation, and extreme spread of a string of velocities.
  #
  # Both apps use this for logged strings and pasted ones alike, so no two
  # screens can report different numbers for the same string.
  class Stats
    # Below this a token is read as something other than a velocity: a shot
    # number in a pasted table, a column index, a group size in inches. No
    # cartridge, airgun, or metric string produces a velocity this low.
    MIN_PLAUSIBLE_VELOCITY = 100

    # A 10-shot SD starts being useful; a 3-shot SD is approximately
    # meaningless. HandloaderPro's detail page uses the same cutoff.
    SMALL_SAMPLE_BELOW = 10

    NUMBER_PATTERN = /-?\d+(?:,\d{3}(?!\d))*(?:\.\d+)?|-?\.\d+/

    attr_reader :velocities

    # Pulls velocities out of pasted text: one per line, comma separated, or a
    # table copied from a chronograph app with shot numbers in front.
    #
    # A comma is a thousands separator only when exactly three digits follow it
    # and then the number ends: "2,845" is one velocity, while "1,2845" (shot
    # number, velocity) and "2841,2842" (two velocities, no space) are two.
    def self.parse(text)
      numbers = text.to_s.scan(NUMBER_PATTERN).map { |token| token.delete(",").to_d }
      new(numbers.select { |n| n >= MIN_PLAUSIBLE_VELOCITY })
    end

    def initialize(velocities)
      @velocities = velocities.map(&:to_d)
    end

    def count
      velocities.size
    end

    def empty?
      velocities.empty?
    end

    def average
      return nil if empty?

      velocities.sum / count
    end

    # Sample standard deviation (n-1 divisor), which is how chronograph apps
    # report SD. Needs at least 2 shots; one shot has no spread.
    def std_dev
      return nil if count < 2

      mean = average
      variance = velocities.sum { |v| (v - mean)**2 } / (count - 1)
      Math.sqrt(variance)
    end

    def extreme_spread
      return nil if empty?

      velocities.max - velocities.min
    end

    def high
      velocities.max
    end

    def low
      velocities.min
    end

    def small_sample?
      count.positive? && count < SMALL_SAMPLE_BELOW
    end
  end
end
