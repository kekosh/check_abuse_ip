# frozen_string_literal: true

class CheckResult < ApplicationRecord
  SUMMARY_STATUS_ORDER = [
    "High Risk",
    "Suspicious",
    "Low Risk",
    "Clean",
    "Whitelisted",
    "Private IP",
    "Invalid IP"
  ].freeze

  belongs_to :check_run

  validates :ip_address, presence: true
  validates :status, presence: true

  scope :ordered_by_risk, -> {
    order(Arel.sql("CASE WHEN abuse_score IS NULL THEN 1 ELSE 0 END ASC, abuse_score DESC, id ASC"))
  }

  scope :by_status, ->(status) {
    status.present? ? where(status: status) : all
  }
end
