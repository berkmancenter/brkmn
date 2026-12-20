# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "Admin Site Settings", type: :request do
  let(:superadmin) { create(:user, :superadmin, confirmed_at: Time.current) }
  let(:regular_user) { create(:user, confirmed_at: Time.current) }

  it "blocks non-superadmins" do
    sign_in(regular_user)
    get admin_site_settings_path
    expect(response).to redirect_to(urls_path)
  end

  it "lets a superadmin update reserved shortcodes, domain rules, and redirector flags" do
    sign_in(superadmin)

    patch admin_site_settings_path, params: {
      app_setting: {
        reserved_shortcodes: "sidekiq\nsettings\npreview\nforbidden-code",
        blocked_domains: "bad.example",
        allowed_domains: "good.example",
        case_insensitive_shortcodes: "0",
        filter_bot_clicks: "0"
      }
    }

    expect(response).to redirect_to(admin_site_settings_path)
    settings = AppSetting.current
    expect(settings.reserved_shortcodes_list).to include("forbidden-code")
    expect(settings.blocked_domains_list).to eq(["bad.example"])
    expect(settings.allowed_domains_list).to eq(["good.example"])
    expect(settings.case_insensitive_shortcodes?).to be(false)
    expect(settings.filter_bot_clicks?).to be(false)
    expect(settings.updated_by).to eq(superadmin)
  end

  it "shows the errors and keeps the saved settings when the input is invalid" do
    AppSetting.current.update!(blocked_domains: "bad.example")
    sign_in(superadmin)

    patch admin_site_settings_path, params: {app_setting: {blocked_domains: "bücher.de"}}

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Blocked domains must use the ASCII")
    expect(AppSetting.current.blocked_domains_list).to eq(["bad.example"])
  end
end
# rubocop:enable Metrics/BlockLength
