# Helpers to route a run of consecutive ports through a single router.
module PortRange
  # A run of at least this many consecutive ports is routed as one range.
  MIN_RANGE_SIZE = 10

  class << self
    # Splits ports into ranges of at least MIN_RANGE_SIZE consecutive ports and
    # the remaining single ports. Returns [ranges, singles], where ranges is an
    # array of Range and singles an array of Integer, both sorted.
    def partition(ports)
      runs = ports.map { Integer(it) }.uniq.sort.slice_when { |a, b| b != a + 1 }
      long_runs, short_runs = runs.partition { it.size >= MIN_RANGE_SIZE }
      [long_runs.map { it.first..it.last }, short_runs.flatten]
    end

    # Returns a regular expression source, for Go's RE2 as well as Ruby, that
    # matches the decimal representation of exactly the integers in range. It
    # can be embedded in a longer pattern as is: any alternation is grouped.
    def pattern(range)
      raise ArgumentError, "invalid range: #{range}" if range.first.negative? || range.first > range.last

      alternatives = digit_lengths(range).map { |length|
        low = [range.first, length == 1 ? 0 : 10**(length - 1)].max
        high = [range.last, 10**length - 1].min
        same_length_pattern(low.to_s, high.to_s)
      }
      return group(alternatives.first) if alternatives.size == 1

      "(?:#{alternatives.join('|')})"
    end

    private

    def digit_lengths(range)
      range.first.to_s.size..range.last.to_s.size
    end

    # low and high are decimal strings of the same length, low <= high.
    def same_length_pattern(low, high)
      return '' if low.empty?
      return low if low == high

      rest = low.size - 1
      if low[1..] == '0' * rest && high[1..] == '9' * rest
        return "#{digit_class(Integer(low[0]), Integer(high[0]))}#{any_digits(rest)}"
      end
      return low[0] + same_length_pattern(low[1..], high[1..]) if low[0] == high[0]

      alternatives = []
      first_full = Integer(low[0])
      if low[1..] != '0' * rest
        alternatives << "#{low[0]}#{group(same_length_pattern(low[1..], '9' * rest))}"
        first_full += 1
      end
      last_full = Integer(high[0])
      if high[1..] != '9' * rest
        last_full -= 1
        tail = "#{high[0]}#{group(same_length_pattern('0' * rest, high[1..]))}"
      end
      alternatives << "#{digit_class(first_full, last_full)}#{any_digits(rest)}" if first_full <= last_full
      alternatives << tail if tail
      alternatives.size == 1 ? alternatives.first : "(?:#{alternatives.join('|')})"
    end

    # Wraps pattern in a non-capturing group unless it is a single group already
    # or has no alternation.
    def group(pattern)
      return pattern if pattern.start_with?('(?:') || !pattern.include?('|')

      "(?:#{pattern})"
    end

    def digit_class(first, last)
      return first.to_s if first == last

      "[#{first}-#{last}]"
    end

    def any_digits(count)
      return '' if count.zero?
      return '[0-9]' if count == 1

      "[0-9]{#{count}}"
    end
  end
end
