# frozen_string_literal: true

require "test_helper"

class WhitelistEntriesControllerTest < ActionDispatch::IntegrationTest
  test "index renders successfully" do
    get whitelist_entries_path
    assert_response :success
    assert_includes response.body, "ホワイトリスト管理"
  end

  test "creates and deletes a whitelist entry" do
    assert_difference("WhitelistEntry.count", 1) do
      post whitelist_entries_path, params: {
        whitelist_entry: { ip_or_cidr: "198.51.100.0/24", memo: "VPN" }
      }
    end
    assert_redirected_to whitelist_entries_path

    entry = WhitelistEntry.find_by!(ip_or_cidr: "198.51.100.0/24")
    assert_difference("WhitelistEntry.count", -1) do
      delete whitelist_entry_path(entry)
    end
    assert_redirected_to whitelist_entries_path
  end

  test "returns 422 on invalid ip_or_cidr" do
    assert_no_difference("WhitelistEntry.count") do
      post whitelist_entries_path, params: {
        whitelist_entry: { ip_or_cidr: "not-an-ip" }
      }
    end
    assert_response :unprocessable_entity
  end

  test "imports sample/whitelist.csv" do
    file = Rack::Test::UploadedFile.new(Rails.root.join("sample/whitelist.csv"), "text/csv")

    assert_difference("WhitelistEntry.count", 2) do
      post import_whitelist_entries_path, params: { csv_file: file }
    end

    assert_redirected_to whitelist_entries_path
    assert WhitelistEntry.exists?(ip_or_cidr: "203.0.113.15")
    assert WhitelistEntry.exists?(ip_or_cidr: "198.51.100.0/24")
  end
end
