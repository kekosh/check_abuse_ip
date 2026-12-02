# frozen_string_literal: true

require "csv"

class IpInputParser
  class InvalidInputError < StandardError; end

  IP_COLUMN_NAME = "ip_address"
  Result = Data.define(:total_rows, :unique_ips, :source_filename)

  def self.parse(csv_file: nil, ip_text: nil)
    new.parse(csv_file: csv_file, ip_text: ip_text)
  end

  def parse(csv_file: nil, ip_text: nil)
    if csv_file.present?
      parse_csv(csv_file)
    elsif ip_text.present?
      parse_text(ip_text)
    else
      raise InvalidInputError, "CSVファイルまたはIPアドレスを入力してください。"
    end
  end

  private

  def parse_csv(csv_file)
    raw = csv_file.read.to_s.force_encoding(Encoding::UTF_8)
    raw = raw.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
    raw = raw.sub(/\A\uFEFF/, "")

    table = CSV.parse(raw, headers: true)
    unless table.headers&.include?(IP_COLUMN_NAME)
      raise InvalidInputError, "CSVに '#{IP_COLUMN_NAME}' カラムが存在しません。"
    end

    unique_ips = table.map { |row| row[IP_COLUMN_NAME]&.strip }.compact.reject(&:empty?).uniq
    raise InvalidInputError, "CSV内に有効なIPアドレス行が見つかりません。" if unique_ips.empty?

    filename = if csv_file.respond_to?(:original_filename) && csv_file.original_filename.present?
      csv_file.original_filename
    elsif csv_file.respond_to?(:path) && csv_file.path.present?
      File.basename(csv_file.path)
    else
      "uploaded.csv"
    end

    Result.new(total_rows: table.size, unique_ips: unique_ips, source_filename: filename)
  rescue CSV::MalformedCSVError => e
    raise InvalidInputError, "CSVの解析に失敗しました: #{e.message}"
  end

  def parse_text(ip_text)
    lines = ip_text.to_s.split(/\r?\n/).map(&:strip).reject(&:empty?)
    lines.shift if lines.first == IP_COLUMN_NAME

    unique_ips = lines.uniq
    raise InvalidInputError, "調査対象のIPアドレスを1件以上入力してください。" if unique_ips.empty?

    Result.new(total_rows: lines.size, unique_ips: unique_ips, source_filename: "直接入力")
  end
end
