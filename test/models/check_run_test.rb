# frozen_string_literal: true

require "test_helper"
require "csv"

class CheckRunTest < ActiveSupport::TestCase
  setup do
    @run = CheckRun.create!(
      status: "completed",
      source_filename: "target_ips.csv",
      total_rows: 7,
      unique_ip_count: 7,
      api_target_count: 4,
      processed_count: 4
    )
    @run.check_results.create!(ip_address: "invalid-ip", abuse_score: nil, status: "Invalid IP")
    @run.check_results.create!(ip_address: "8.8.8.8", abuse_score: 0, status: "Clean")
    @run.check_results.create!(ip_address: "185.220.101.5", abuse_score: 100, status: "High Risk")
    @run.check_results.create!(ip_address: "141.98.11.22", abuse_score: 24, status: "Suspicious")
    @run.check_results.create!(ip_address: "192.168.1.50", abuse_score: 0, status: "Private IP")
    @run.check_results.create!(ip_address: "203.0.113.15", abuse_score: 0, status: "Whitelisted")
    @run.check_results.create!(ip_address: "198.51.100.1", abuse_score: nil, status: "API Error")
  end

  test "ordered_by_risk sorts descending by abuse_score with NULL scores last" do
    ordered = @run.check_results.ordered_by_risk.to_a
    scores = ordered.map(&:abuse_score)

    assert_equal [ 100, 24, 0, 0, 0, nil, nil ], scores
    assert_equal "185.220.101.5", ordered.first.ip_address
    assert_equal [ "Invalid IP", "API Error" ], ordered.last(2).map(&:status)
  end

  test "status_summary keeps standard order including zeros and appends error statuses" do
    summary = @run.status_summary
    expected_keys = [
      "High Risk",
      "Suspicious",
      "Low Risk",
      "Clean",
      "Whitelisted",
      "Private IP",
      "Invalid IP",
      "API Error"
    ]

    assert_equal expected_keys, summary.keys
    assert_equal 1, summary["High Risk"]
    assert_equal 0, summary["Low Risk"]
    assert_equal 1, summary["API Error"]
  end

  test "to_csv exports headers and risk-ordered rows matching CLI specification" do
    csv_text = @run.to_csv
    rows = CSV.parse(csv_text, headers: true)

    assert_equal %w[ip_address abuse_score status], rows.headers
    assert_equal "185.220.101.5", rows[0]["ip_address"]
    assert_equal "100", rows[0]["abuse_score"]
    assert_equal "High Risk", rows[0]["status"]
    assert_nil rows[5]["abuse_score"]
    assert_equal "Invalid IP", rows[5]["status"]
  end
end
