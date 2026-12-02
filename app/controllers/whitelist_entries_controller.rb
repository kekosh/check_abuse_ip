# frozen_string_literal: true

class WhitelistEntriesController < ApplicationController
  def index
    @whitelist_entry = WhitelistEntry.new
    @whitelist_entries = WhitelistEntry.ordered
  end

  def create
    @whitelist_entry = WhitelistEntry.new(whitelist_entry_params)

    if @whitelist_entry.save
      redirect_to whitelist_entries_path, notice: "ホワイトリストに '#{@whitelist_entry.ip_or_cidr}' を追加しました。"
    else
      @whitelist_entries = WhitelistEntry.ordered
      render :index, status: :unprocessable_entity
    end
  end

  def destroy
    entry = WhitelistEntry.find(params[:id])
    entry.destroy!
    redirect_to whitelist_entries_path, notice: "ホワイトリストから '#{entry.ip_or_cidr}' を削除しました。"
  end

  def import
    result = WhitelistCsvImporter.import(params[:csv_file])
    redirect_to whitelist_entries_path,
                notice: "CSVインポート完了（追加: #{result.added} 件 / 重複スキップ: #{result.skipped_duplicate} 件 / 無効スキップ: #{result.skipped_invalid} 件）"
  rescue WhitelistCsvImporter::InvalidCsvError => e
    redirect_to whitelist_entries_path, alert: e.message
  end

  private

  def whitelist_entry_params
    params.require(:whitelist_entry).permit(:ip_or_cidr, :memo)
  end
end
