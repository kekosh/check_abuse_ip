# frozen_string_literal: true

class CheckRunsController < ApplicationController
  before_action :set_check_run, only: %i[show export destroy]

  def index
    @check_runs = CheckRun.recent.limit(100)
    run_ids = @check_runs.map(&:id)
    @risk_counts = if run_ids.any?
      CheckResult
        .where(check_run_id: run_ids, status: [ "High Risk", "Suspicious" ])
        .group(:check_run_id, :status)
        .count
    else
      {}
    end
  end

  def new
    @whitelist_count = WhitelistEntry.count
    @recent_runs = CheckRun.recent.limit(5)
    recent_ids = @recent_runs.map(&:id)
    @risk_counts = if recent_ids.any?
      CheckResult
        .where(check_run_id: recent_ids, status: [ "High Risk", "Suspicious" ])
        .group(:check_run_id, :status)
        .count
    else
      {}
    end
  end

  def create
    parsed = IpInputParser.parse(csv_file: params[:csv_file], ip_text: params[:ip_text])
    classified = IpClassifier.new.classify(parsed.unique_ips)

    ApiKeyLoader.new.load! if classified.target_ips.any?

    whitelisted_count = classified.preclassified_results.count { |r| r[:status] == "Whitelisted" }
    private_ip_count  = classified.preclassified_results.count { |r| r[:status] == "Private IP" }
    invalid_ip_count  = classified.preclassified_results.count { |r| r[:status] == "Invalid IP" }
    api_target_count  = classified.target_ips.size
    now = Time.current

    @check_run = ActiveRecord::Base.transaction do
      run = CheckRun.create!(
        status: api_target_count.zero? ? "completed" : "pending",
        source_filename: parsed.source_filename,
        total_rows: parsed.total_rows,
        unique_ip_count: parsed.unique_ips.size,
        whitelisted_count: whitelisted_count,
        private_ip_count: private_ip_count,
        invalid_ip_count: invalid_ip_count,
        api_target_count: api_target_count,
        processed_count: 0,
        started_at: api_target_count.zero? ? now : nil,
        completed_at: api_target_count.zero? ? now : nil
      )

      if classified.preclassified_results.any?
        records = classified.preclassified_results.map do |item|
          item.merge(check_run_id: run.id, created_at: now, updated_at: now)
        end
        CheckResult.insert_all!(records)
      end

      run
    end

    if classified.target_ips.any?
      IpCheckJob.perform_later(@check_run.id, classified.target_ips)
      redirect_to check_run_path(@check_run), notice: "IPチェックを開始しました（外部API照会対象: #{api_target_count} 件）。"
    else
      redirect_to check_run_path(@check_run), notice: "すべてのIPが事前仕分けで判定完了しました（API消費なし）。"
    end
  rescue IpInputParser::InvalidInputError, ApiKeyLoader::MissingApiKeyError => e
    redirect_to new_check_run_path, alert: e.message
  end

  def show
    @selected_status = params[:status].presence
    @summary = @check_run.status_summary
    @results = @check_run.check_results.by_status(@selected_status).ordered_by_risk
  end

  def export
    timestamp = (@check_run.created_at || Time.current).strftime("%Y%m%d_%H%M%S")
    send_data(
      @check_run.to_csv,
      filename: "abuse_check_result_#{timestamp}.csv",
      type: "text/csv; charset=utf-8",
      disposition: "attachment"
    )
  end

  def destroy
    @check_run.destroy!
    redirect_to check_runs_path, notice: "実行履歴を削除しました。"
  end

  private

  def set_check_run
    @check_run = CheckRun.find(params[:id])
  end
end
