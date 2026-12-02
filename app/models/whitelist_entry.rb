# frozen_string_literal: true

require "ipaddr"

class WhitelistEntry < ApplicationRecord
  normalizes :ip_or_cidr, with: ->(value) { value.to_s.strip }
  normalizes :memo, with: ->(value) { value.to_s.strip.presence }

  validates :ip_or_cidr, presence: true, uniqueness: true
  validate :valid_ip_or_cidr_format

  scope :ordered, -> { order(created_at: :desc, id: :desc) }

  def to_ipaddr
    IPAddr.new(ip_or_cidr)
  end

  private

  def valid_ip_or_cidr_format
    return if ip_or_cidr.blank?

    IPAddr.new(ip_or_cidr)
  rescue IPAddr::InvalidAddressError, IPAddr::AddressFamilyError
    errors.add(:ip_or_cidr, "は有効なIPアドレスまたはCIDR形式で入力してください")
  end
end
