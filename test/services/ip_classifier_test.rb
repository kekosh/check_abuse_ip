# frozen_string_literal: true

require "test_helper"

class IpClassifierTest < ActiveSupport::TestCase
  test "classifies IPs with priority Invalid > Private > Whitelisted > API target" do
    whitelist = [ IPAddr.new("203.0.113.15"), IPAddr.new("198.51.100.0/24"), IPAddr.new("2001:db8::/32") ]
    classifier = IpClassifier.new(whitelist_ipaddrs: whitelist)

    ips = [
      "invalid-ip-string",
      "192.168.1.50",
      "127.0.0.1",
      "203.0.113.15",
      "198.51.100.88",
      "185.220.101.5",
      "8.8.8.8"
    ]

    result = classifier.classify(ips)
    by_ip = result.preclassified_results.index_by { |r| r[:ip_address] }

    assert_equal [ "185.220.101.5", "8.8.8.8" ], result.target_ips
    assert_equal({ ip_address: "invalid-ip-string", abuse_score: nil, status: "Invalid IP" }, by_ip["invalid-ip-string"])
    assert_equal({ ip_address: "192.168.1.50", abuse_score: 0, status: "Private IP" }, by_ip["192.168.1.50"])
    assert_equal({ ip_address: "127.0.0.1", abuse_score: 0, status: "Private IP" }, by_ip["127.0.0.1"])
    assert_equal({ ip_address: "203.0.113.15", abuse_score: 0, status: "Whitelisted" }, by_ip["203.0.113.15"])
    assert_equal({ ip_address: "198.51.100.88", abuse_score: 0, status: "Whitelisted" }, by_ip["198.51.100.88"])
  end
end
