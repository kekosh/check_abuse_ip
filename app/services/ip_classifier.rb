# frozen_string_literal: true

require "ipaddr"

class IpClassifier
  Result = Data.define(:target_ips, :preclassified_results)

  def initialize(whitelist_ipaddrs: nil)
    @whitelist_ipaddrs = whitelist_ipaddrs || WhitelistEntry.all.map(&:to_ipaddr)
  end

  def classify(unique_ips)
    target_ips = []
    preclassified_results = []

    unique_ips.each do |ip_str|
      begin
        ip_obj = IPAddr.new(ip_str)
      rescue IPAddr::InvalidAddressError, IPAddr::AddressFamilyError
        preclassified_results << { ip_address: ip_str, abuse_score: nil, status: "Invalid IP" }
        next
      end

      if private_ip?(ip_obj)
        preclassified_results << { ip_address: ip_str, abuse_score: 0, status: "Private IP" }
      elsif whitelisted?(ip_obj)
        preclassified_results << { ip_address: ip_str, abuse_score: 0, status: "Whitelisted" }
      else
        target_ips << ip_str
      end
    end

    Result.new(target_ips: target_ips, preclassified_results: preclassified_results)
  end

  private

  def private_ip?(ip_obj)
    ip_obj.private? || ip_obj.loopback?
  end

  def whitelisted?(ip_obj)
    @whitelist_ipaddrs.any? do |allowed|
      allowed.include?(ip_obj)
    rescue IPAddr::InvalidAddressError, IPAddr::AddressFamilyError
      false
    end
  end
end
