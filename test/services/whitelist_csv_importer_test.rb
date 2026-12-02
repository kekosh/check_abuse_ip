# frozen_string_literal: true

require "test_helper"
require "stringio"

class WhitelistCsvImporterTest < ActiveSupport::TestCase
  test "imports valid rows and skips duplicates and invalid entries" do
    WhitelistEntry.create!(ip_or_cidr: "203.0.113.15")

    csv = StringIO.new(<<~CSV)
      ip_or_cidr,memo
      203.0.113.15,既存重複
      198.51.100.0/24,オフィス
      invalid-entry,不正
      2001:db8::/32,IPv6
    CSV

    result = WhitelistCsvImporter.import(csv)

    assert_equal 2, result.added
    assert_equal 1, result.skipped_duplicate
    assert_equal 1, result.skipped_invalid
    assert WhitelistEntry.exists?(ip_or_cidr: "198.51.100.0/24", memo: "オフィス")
    assert WhitelistEntry.exists?(ip_or_cidr: "2001:db8::/32")
  end

  test "raises InvalidCsvError when ip_or_cidr header is missing" do
    csv = StringIO.new("ip\n203.0.113.15\n")
    assert_raises(WhitelistCsvImporter::InvalidCsvError) do
      WhitelistCsvImporter.import(csv)
    end
  end
end
