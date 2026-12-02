# frozen_string_literal: true

class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :api_key_configured?

  private

  def api_key_configured?
    @api_key_configured = ApiKeyLoader.new.configured? if @api_key_configured.nil?
    @api_key_configured
  end
end
