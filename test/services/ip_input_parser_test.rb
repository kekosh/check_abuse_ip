# frozen_string_literal: true

require "test_helper"
require "stringio"

class IpInputParserTest < ActiveSupport::TestCase
  test "parses sample target_ips.csv and deduplicates entries" do
    csv = StringIO.new("\uFEFFip_address\n 185.220.101.5 \n8.8.8.8\n8.8.8.8\n\n")
    result = IpInputParser.parse(csv_file: csv)

    assert_equal 4, result.total_rows
    assert_equal [ "185.220.101.5", "8.8.8.8" ], result.unique_ips
  end

  test "raises when ip_address header is missing" do
    csv = StringIO.new("address\n8.8.8.8\n")
    assert_raises(IpInputParser::InvalidInputError) do
      IpInputParser.parse(csv_file: csv)
    end
  end

  test "parses newline separated text input and skips optional header line" do
    result = IpInputParser.parse(ip_text: "ip_address\n1.1.1.1\n8.8.8.8\n1.1.1.1\n")

    assert_equal 3, result.total_rows
    assert_equal [ "1.1.1.1", "8.8.8.8" ], result.unique_ips
    assert_equal "直接入力", result.source_filename
  end

  test "raises when both csv_file and ip_text are blank" do
    assert_raises(IpInputParser::InvalidInputError) do
      IpInputParser.parse(csv_file: nil, ip_text: "   ")
    end
  end
end
