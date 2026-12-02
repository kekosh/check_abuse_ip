# frozen_string_literal: true

require "csv"

class WhitelistCsvImporter
  class InvalidCsvError < StandardError; end

  WHITELIST_COL_NAME = "ip_or_cidr"
  MEMO_COL_NAME = "memo"
  Result = Data.define(:added, :skipped_duplicate, :skipped_invalid)

  def self.import(csv_file)
    new.import(csv_file)
  end

  def import(csv_file)
    raise InvalidCsvError, "インポートするCSVファイルを選択してください。" if csv_file.blank?

    raw = csv_file.read.to_s.force_encoding(Encoding::UTF_8)
    raw = raw.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
    raw = raw.sub(/\A\uFEFF/, "")

    table = CSV.parse(raw, headers: true)
    unless table.headers&.include?(WHITELIST_COL_NAME)
      raise InvalidCsvError, "CSVに '#{WHITELIST_COL_NAME}' カラムが存在しません。"
    end

    added = 0
    skipped_duplicate = 0
    skipped_invalid = 0

    table.each do |row|
      val = row[WHITELIST_COL_NAME]&.strip
      next if val.nil? || val.empty?

      memo = row[MEMO_COL_NAME]&.strip.presence
      entry = WhitelistEntry.new(ip_or_cidr: val, memo: memo)

      if entry.save
        added += 1
      elsif entry.errors.of_kind?(:ip_or_cidr, :taken)
        skipped_duplicate += 1
      else
        skipped_invalid += 1
      end
    end

    Result.new(added: added, skipped_duplicate: skipped_duplicate, skipped_invalid: skipped_invalid)
  rescue CSV::MalformedCSVError => e
    raise InvalidCsvError, "CSVの解析に失敗しました: #{e.message}"
  end
end
