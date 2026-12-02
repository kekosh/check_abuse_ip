# frozen_string_literal: true

require "test_helper"

class WhitelistEntryTest < ActiveSupport::TestCase
  test "validates single IPv4, IPv6, and CIDR formats" do
    assert WhitelistEntry.new(ip_or_cidr: "203.0.113.15", memo: "オフィス").valid?
    assert WhitelistEntry.new(ip_or_cidr: "198.51.100.0/24").valid?
    assert WhitelistEntry.new(ip_or_cidr: "2001:db8::/32").valid?
  end

  test "strips surrounding whitespace on normalization" do
    entry = WhitelistEntry.create!(ip_or_cidr: "  203.0.113.20  ", memo: "  VPN  ")
    assert_equal "203.0.113.20", entry.ip_or_cidr
    assert_equal "VPN", entry.memo
  end

  test "rejects invalid IP or CIDR" do
    entry = WhitelistEntry.new(ip_or_cidr: "invalid-ip")
    assert_not entry.valid?
    assert entry.errors[:ip_or_cidr].any?
  end

  test "enforces uniqueness of ip_or_cidr" do
    WhitelistEntry.create!(ip_or_cidr: "203.0.113.99")
    duplicate = WhitelistEntry.new(ip_or_cidr: "203.0.113.99")
    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:ip_or_cidr, :taken)
  end
end
