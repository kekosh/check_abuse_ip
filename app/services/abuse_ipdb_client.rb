# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

class AbuseIpdbClient
  ENDPOINT = URI("https://api.abuseipdb.com/api/v2/check").freeze
  MAX_AGE_IN_DAYS = "90"
  OPEN_TIMEOUT = 10
  READ_TIMEOUT = 10

  Result = Data.define(:score, :status, :rate_limited)

  def initialize(api_key:, http_requester: nil)
    @api_key = api_key
    @http_requester = http_requester || method(:perform_http_request)
  end

  def check(ip)
    response = @http_requester.call(build_uri(ip), @api_key)

    case response.code.to_i
    when 200
      body = JSON.parse(response.body)
      score = (body["data"] || {})["abuseConfidenceScore"]
      if score.nil?
        Result.new(score: nil, status: "API Error", rate_limited: false)
      else
        Result.new(score: score, status: determine_status(score), rate_limited: false)
      end
    when 429
      Rails.logger.warn("[AbuseIpdbClient] API rate limit reached while checking #{ip}")
      Result.new(score: nil, status: "API Error (Rate Limit)", rate_limited: true)
    else
      Rails.logger.warn("[AbuseIpdbClient] API error [#{ip}]: HTTP #{response.code}")
      Result.new(score: nil, status: "API Error", rate_limited: false)
    end
  rescue StandardError => e
    Rails.logger.warn("[AbuseIpdbClient] Request error [#{ip}]: #{e.class} #{e.message}")
    Result.new(score: nil, status: "API Error", rate_limited: false)
  end

  def determine_status(score)
    case score
    when 80..100 then "High Risk"
    when 20..79  then "Suspicious"
    when 1..19   then "Low Risk"
    when 0       then "Clean"
    else              "Unknown"
    end
  end

  private

  def build_uri(ip)
    uri = ENDPOINT.dup
    uri.query = URI.encode_www_form(ipAddress: ip, maxAgeInDays: MAX_AGE_IN_DAYS, verbose: "false")
    uri
  end

  def perform_http_request(uri, api_key)
    request = Net::HTTP::Get.new(uri)
    request["Accept"] = "application/json"
    request["Key"] = api_key

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.open_timeout = OPEN_TIMEOUT
    http.read_timeout = READ_TIMEOUT
    http.request(request)
  end
end
