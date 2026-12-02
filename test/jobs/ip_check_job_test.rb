# frozen_string_literal: true

require "test_helper"

class IpCheckJobTest < ActiveJob::TestCase
  class StubClient
    def initialize(responses)
      @responses = responses
    end

    def check(ip)
      @responses.fetch(ip)
    end
  end

  setup do
    @original_sleep = IpCheckJob.sleep_interval
    @original_factory = IpCheckJob.client_factory
    IpCheckJob.sleep_interval = 0
  end

  teardown do
    IpCheckJob.sleep_interval = @original_sleep
    IpCheckJob.client_factory = @original_factory
  end

  test "completes check run and persists API scores" do
    run = CheckRun.create!(
      status: "pending",
      source_filename: "target_ips.csv",
      total_rows: 2,
      unique_ip_count: 2,
      api_target_count: 2
    )

    stub = StubClient.new(
      "185.220.101.5" => AbuseIpdbClient::Result.new(score: 100, status: "High Risk", rate_limited: false),
      "8.8.8.8"       => AbuseIpdbClient::Result.new(score: 0, status: "Clean", rate_limited: false)
    )
    IpCheckJob.client_factory = ->(_api_key) { stub }

    with_stubbed_api_key("test-key") do
      IpCheckJob.perform_now(run.id, [ "185.220.101.5", "8.8.8.8" ])
    end

    run.reload
    assert_equal "completed", run.status
    assert_equal 2, run.processed_count
    assert_not_nil run.completed_at

    results = run.check_results.ordered_by_risk.to_a
    assert_equal [ "185.220.101.5", "8.8.8.8" ], results.map(&:ip_address)
    assert_equal [ 100, 0 ], results.map(&:abuse_score)
    assert_equal [ "High Risk", "Clean" ], results.map(&:status)
  end

  test "marks remaining IPs as API Error (Rate Limit) and stops on HTTP 429" do
    run = CheckRun.create!(
      status: "pending",
      source_filename: "target_ips.csv",
      total_rows: 3,
      unique_ip_count: 3,
      api_target_count: 3
    )

    stub = StubClient.new(
      "185.220.101.5" => AbuseIpdbClient::Result.new(score: 90, status: "High Risk", rate_limited: false),
      "141.98.11.22"  => AbuseIpdbClient::Result.new(score: nil, status: "API Error (Rate Limit)", rate_limited: true)
    )
    IpCheckJob.client_factory = ->(_api_key) { stub }

    with_stubbed_api_key("test-key") do
      IpCheckJob.perform_now(run.id, [ "185.220.101.5", "141.98.11.22", "8.8.8.8" ])
    end

    run.reload
    assert_equal "rate_limited", run.status
    assert_equal 3, run.processed_count
    assert_not_nil run.error_message

    results_by_ip = run.check_results.index_by(&:ip_address)
    assert_equal "High Risk", results_by_ip["185.220.101.5"].status
    assert_equal "API Error (Rate Limit)", results_by_ip["141.98.11.22"].status
    assert_nil results_by_ip["141.98.11.22"].abuse_score
    assert_equal "API Error (Rate Limit)", results_by_ip["8.8.8.8"].status
    assert_nil results_by_ip["8.8.8.8"].abuse_score
  end

  private

  def with_stubbed_api_key(key)
    original_new = ApiKeyLoader.method(:new)
    fake_loader = Struct.new(:key) do
      def load!
        key
      end
    end.new(key)

    ApiKeyLoader.define_singleton_method(:new) { |**_kwargs| fake_loader }
    yield
  ensure
    ApiKeyLoader.define_singleton_method(:new, original_new)
  end
end
