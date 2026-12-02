# frozen_string_literal: true

require "csv"

class CheckRun < ApplicationRecord
  STATUSES = %w[pending running completed rate_limited failed].freeze

  has_many :check_results, dependent: :destroy

  validates :status, presence: true, inclusion: { in: STATUSES }

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  def in_progress?
    status.in?(%w[pending running])
  end

  def progress_percentage
    return 100 if !in_progress? || api_target_count.to_i.zero?

    ((processed_count.to_f / api_target_count) * 100).round.clamp(0, 100)
  end

  def status_summary
    counts = check_results.group(:status).count
    summary = {}

    CheckResult::SUMMARY_STATUS_ORDER.each do |status_name|
      summary[status_name] = counts.fetch(status_name, 0)
    end

    counts.each do |status_name, count|
      next if summary.key?(status_name) || count.zero?

      summary[status_name] = count
    end

    summary
  end

  def to_csv
    CSV.generate(headers: %w[ip_address abuse_score status], write_headers: true) do |csv|
      check_results.ordered_by_risk.each do |result|
        csv << [ result.ip_address, result.abuse_score, result.status ]
      end
    end
  end
end
