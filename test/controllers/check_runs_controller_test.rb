# frozen_string_literal: true

require "test_helper"
require "csv"

class CheckRunsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "root renders new check page" do
    get root_path
    assert_response :success
    assert_includes response.body, "不審アクセスIPチェック"
  end

  test "completes immediately without enqueuing job when all IPs are preclassified" do
    WhitelistEntry.create!(ip_or_cidr: "203.0.113.15")

    assert_no_enqueued_jobs(only: IpCheckJob) do
      assert_difference("CheckRun.count", 1) do
        post check_runs_path, params: {
          ip_text: "192.168.1.50\n127.0.0.1\n203.0.113.15\ninvalid-ip"
        }
      end
    end

    run = CheckRun.order(:id).last
    assert_redirected_to check_run_path(run)
    assert_equal "completed", run.status
    assert_equal 0, run.api_target_count
    assert_equal 1, run.whitelisted_count
    assert_equal 2, run.private_ip_count
    assert_equal 1, run.invalid_ip_count

    get check_run_path(run)
    assert_response :success
    assert_includes response.body, "203.0.113.15"
    assert_includes response.body, "Whitelisted"

    get export_check_run_path(run)
    assert_response :success
    assert_equal "text/csv; charset=utf-8", response.content_type
    rows = CSV.parse(response.body, headers: true)
    assert_equal %w[ip_address abuse_score status], rows.headers
    assert_equal 4, rows.size
  end

  test "uploads sample/target_ips.csv and enqueues IpCheckJob for non-excluded IPs" do
    WhitelistEntry.create!(ip_or_cidr: "203.0.113.15")
    WhitelistEntry.create!(ip_or_cidr: "198.51.100.0/24")

    file = Rack::Test::UploadedFile.new(Rails.root.join("sample/target_ips.csv"), "text/csv")

    with_stubbed_api_key("dummy-key") do
      assert_enqueued_with(
        job: IpCheckJob,
        args: ->(args) { args[1] == [ "185.220.101.5", "141.98.11.22", "141.98.11.11", "8.8.8.8" ] }
      ) do
        post check_runs_path, params: { csv_file: file }
      end
    end

    run = CheckRun.order(:id).last
    assert_redirected_to check_run_path(run)
    assert_equal "pending", run.status
    assert_equal "target_ips.csv", run.source_filename
    assert_equal 9, run.unique_ip_count
    assert_equal 2, run.whitelisted_count
    assert_equal 2, run.private_ip_count
    assert_equal 1, run.invalid_ip_count
    assert_equal 4, run.api_target_count
  end

  test "index and destroy manage check run history" do
    run = CheckRun.create!(status: "completed", source_filename: "sample.csv", total_rows: 1, unique_ip_count: 1)

    get check_runs_path
    assert_response :success
    assert_includes response.body, "sample.csv"

    assert_difference("CheckRun.count", -1) do
      delete check_run_path(run)
    end
    assert_redirected_to check_runs_path
  end

  private

  def with_stubbed_api_key(key)
    original_new = ApiKeyLoader.method(:new)
    fake_loader = Struct.new(:key) do
      def configured?
        true
      end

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
