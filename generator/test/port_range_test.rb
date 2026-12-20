require 'test/unit'
require_relative '../port_range'

class PortRangeTest < Test::Unit::TestCase
  sub_test_case(".partition") do
    test("groups ten or more consecutive ports") do
      ports = (3000..3999).map(&:to_s) + %w[80 443 8000 8001 8002 8003 8004 8005 8006 8007 8008]

      ranges, singles = PortRange.partition(ports)

      assert_equal [3000..3999], ranges
      assert_equal [80, 443, 8000, 8001, 8002, 8003, 8004, 8005, 8006, 8007, 8008], singles
    end

    test("groups exactly ten consecutive ports") do
      ranges, singles = PortRange.partition((5000..5009).map(&:to_s).reverse)

      assert_equal [5000..5009], ranges
      assert_empty singles
    end

    test("keeps several ranges apart") do
      ports = (3000..3019).to_a + (3021..3040).to_a

      ranges, singles = PortRange.partition(ports)

      assert_equal [3000..3019, 3021..3040], ranges
      assert_empty singles
    end
  end

  sub_test_case(".pattern") do
    test("is short") do
      assert_equal '3[0-9]{3}', PortRange.pattern(3000..3999)
      assert_equal '(?:30(?:0[1-9]|10))', PortRange.pattern(3001..3010)
    end

    test("matches exactly the integers in range") do
      random = Random.new(1)
      ranges = [0..0, 0..9, 9..10, 1..65_535, 3000..3999, 99..1000, 1234..5678, 3001..3010]
      ranges += Array.new(200) {
        first = random.rand(0..70_000)
        first..(first + random.rand(0..random.rand(1..20_000)))
      }

      ranges.each do |range|
        # Embedded between other characters, as the router rule does.
        regexp = Regexp.new("\\Aa-#{PortRange.pattern(range)}\\.b\\z")
        candidates = [*([range.first - 20, 0].max..range.first + 20), *(range.last - 20..range.last + 20),
                      *Array.new(300) { random.rand(0..80_000) }]
        candidates.uniq.each do |n|
          assert_equal range.cover?(n), regexp.match?("a-#{n}.b"), "#{range}: #{n}"
        end
        assert_false regexp.match?("a-0#{range.first}.b"), "#{range}: leading zero" unless range.first.zero?
      end
    end
  end
end
