# frozen_string_literal: true

require "yaml"

class ApiKeyLoader
  class MissingApiKeyError < StandardError; end

  DEFAULT_PLACEHOLDER = "YOUR_ABUSEIPDB_API_KEY_HERE"
  TEMPLATE = <<~YAML
    # AbuseIPDB API Configuration
    # https://www.abuseipdb.com/account/api から取得したAPIキーを設定してください
    api_key: "#{DEFAULT_PLACEHOLDER}"
  YAML

  def initialize(config_path: Rails.root.join("config.yml"))
    @config_path = Pathname.new(config_path)
  end

  def configured?
    return false unless @config_path.exist?

    api_key = read_api_key
    valid_key?(api_key)
  rescue StandardError
    false
  end

  def load!
    ensure_config_file!
    api_key = read_api_key

    unless valid_key?(api_key)
      raise MissingApiKeyError, "#{@config_path} の 'api_key' が未設定または初期値のままです。有効なAPIキーを設定してください。"
    end

    api_key.to_s.strip
  end

  private

  def ensure_config_file!
    return if @config_path.exist?

    File.write(@config_path, TEMPLATE)
    File.chmod(0o600, @config_path)
    raise MissingApiKeyError, "設定ファイルが見つからないためテンプレートを作成しました (#{@config_path})。'api_key' を設定して再度実行してください。"
  end

  def read_api_key
    config = YAML.safe_load_file(@config_path) || {}
    config["api_key"]
  end

  def valid_key?(api_key)
    key = api_key.to_s.strip
    key.present? && key != DEFAULT_PLACEHOLDER
  end
end
