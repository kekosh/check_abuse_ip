# frozen_string_literal: true

require "test_helper"
require "tmpdir"

class ApiKeyLoaderTest < ActiveSupport::TestCase
  test "generates template with 0600 permissions and raises when missing" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "config.yml")
      loader = ApiKeyLoader.new(config_path: path)

      assert_not loader.configured?
      assert_raises(ApiKeyLoader::MissingApiKeyError) { loader.load! }
      assert File.exist?(path)
      assert_equal 0o600, File.stat(path).mode & 0o777
    end
  end

  test "raises when api_key is placeholder or blank" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "config.yml")
      File.write(path, "api_key: \"YOUR_ABUSEIPDB_API_KEY_HERE\"\n")
      loader = ApiKeyLoader.new(config_path: path)

      assert_not loader.configured?
      assert_raises(ApiKeyLoader::MissingApiKeyError) { loader.load! }
    end
  end

  test "returns api_key when properly configured" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "config.yml")
      File.write(path, "api_key: \"test-secret-key-123\"\n")
      loader = ApiKeyLoader.new(config_path: path)

      assert loader.configured?
      assert_equal "test-secret-key-123", loader.load!
    end
  end
end
