# frozen_string_literal: true

require "test_helper"

class AbuseIpdbClientTest < ActiveSupport::TestCase
  FakeResponse = Struct.new(:code, :body)

  test "returns expected statuses for 200 responses across all score ranges" do
    cases = {
      100 => "High Risk",
      80  => "High Risk",
      79  => "Suspicious",
      20  => "Suspicious",
      19  => "Low Risk",
      1   => "Low Risk",
      0   => "Clean"
    }

    cases.each do |score, expected_status|
      client = AbuseIpdbClient.new(
        api_key: "dummy",
        http_requester: ->(uri, key) {
          assert_equal "dummy", key
          assert_includes uri.query, "maxAgeInDays=90"
          assert_includes uri.query, "verbose=false"
          FakeResponse.new("200", { data: { abuseConfidenceScore: score } }.to_json)
        }
      )

      result = client.check("8.8.8.8")
      assert_equal score, result.score
      assert_equal expected_status, result.status
      assert_not result.rate_limited
    end
  end

  test "returns rate_limited result on HTTP 429" do
    client = AbuseIpdbClient.new(
      api_key: "dummy",
      http_requester: ->(_uri, _key) { FakeResponse.new("429", "{}") }
    )

    result = client.check("8.8.8.8")
    assert_nil result.score
    assert_equal "API Error (Rate Limit)", result.status
    assert result.rate_limited
  end

  test "returns API Error on non-200 HTTP responses and network exceptions" do
    error_client = AbuseIpdbClient.new(
      api_key: "dummy",
      http_requester: ->(_uri, _key) { FakeResponse.new("500", "Internal Server Error") }
    )
    assert_equal "API Error", error_client.check("8.8.8.8").status

    timeout_client = AbuseIpdbClient.new(
      api_key: "dummy",
      http_requester: ->(_uri, _key) { raise Net::ReadTimeout }
    )
    result = timeout_client.check("8.8.8.8")
    assert_nil result.score
    assert_equal "API Error", result.status
    assert_not result.rate_limited
  end
end
