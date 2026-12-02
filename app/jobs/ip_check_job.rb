# frozen_string_literal: true

class IpCheckJob < ApplicationJob
  queue_as :default

  class_attribute :sleep_interval, default: 0.2
  class_attribute :client_factory, default: ->(api_key) { AbuseIpdbClient.new(api_key: api_key) }

  def perform(check_run_id, target_ips)
    check_run = CheckRun.find_by(id: check_run_id)
    return unless check_run

    api_key = ApiKeyLoader.new.load!
    client = client_factory.call(api_key)

    check_run.update!(status: "running", started_at: Time.current)
    broadcast_progress(check_run)

    rate_limited = false

    target_ips.each_with_index do |ip, index|
      result = client.check(ip)

      if result.rate_limited
        rate_limited = true
        now = Time.current
        remaining_records = target_ips[index..].map do |remaining_ip|
          {
            check_run_id: check_run.id,
            ip_address: remaining_ip,
            abuse_score: nil,
            status: "API Error (Rate Limit)",
            created_at: now,
            updated_at: now
          }
        end
        CheckResult.insert_all!(remaining_records) if remaining_records.any?

        check_run.update!(
          processed_count: target_ips.size,
          status: "rate_limited",
          completed_at: now,
          error_message: "AbuseIPDB API のリクエスト上限（レートリミット）に達したため、残りの照会を中断しました。"
        )
        break
      else
        check_run.check_results.create!(
          ip_address: ip,
          abuse_score: result.score,
          status: result.status
        )
        check_run.update!(processed_count: index + 1)
        broadcast_progress(check_run)
      end

      sleep(sleep_interval) if sleep_interval.positive? && index < target_ips.size - 1
    end

    unless rate_limited
      check_run.update!(status: "completed", completed_at: Time.current)
    end

    broadcast_completion(check_run)
  rescue StandardError => e
    Rails.logger.error("[IpCheckJob] CheckRun##{check_run_id} failed: #{e.class} #{e.message}")
    check_run&.update(status: "failed", completed_at: Time.current, error_message: e.message)
    broadcast_completion(check_run) if check_run
  end

  private

  def broadcast_progress(check_run)
    Turbo::StreamsChannel.broadcast_replace_to(
      check_run,
      target: ActionView::RecordIdentifier.dom_id(check_run, :progress),
      partial: "check_runs/progress",
      locals: { check_run: check_run }
    )
  end

  def broadcast_completion(check_run)
    broadcast_progress(check_run)
    Turbo::StreamsChannel.broadcast_replace_to(
      check_run,
      target: ActionView::RecordIdentifier.dom_id(check_run, :results),
      partial: "check_runs/results_section",
      locals: {
        check_run: check_run,
        selected_status: nil,
        summary: check_run.status_summary,
        results: check_run.check_results.ordered_by_risk
      }
    )
  end
end
