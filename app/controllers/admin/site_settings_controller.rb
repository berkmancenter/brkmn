# frozen_string_literal: true

module Admin
  class SiteSettingsController < ApplicationController
    before_action :authenticate_user!
    before_action :require_superadmin!

    def show
      @page_title = "Site settings - Settings - #{REDIRECT_DOMAIN}"
      @settings = AppSetting.current
    end

    def update
      @page_title = "Site settings - Settings - #{REDIRECT_DOMAIN}"
      @settings = AppSetting.current
      @settings.assign_attributes(site_settings_params.merge(updated_by: current_user))

      if @settings.save
        redirect_to admin_site_settings_path, notice: "Site settings were saved.", status: :see_other
      else
        render :show, status: :unprocessable_content
      end
    end

    private

    def require_superadmin!
      return if current_user.superadmin?

      redirect_to urls_path, alert: "Only superadmins can manage site settings.", status: :see_other
    end

    def site_settings_params
      params.expect(
        app_setting: %i[
          reserved_shortcodes
          blocked_domains
          allowed_domains
          case_insensitive_shortcodes
          filter_bot_clicks
          footer_text
          show_brand_image
        ]
      )
    end
  end
end
