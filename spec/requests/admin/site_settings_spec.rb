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
        filter_bot_clicks: "0",
        footer_text: "  Example Lab  ",
        show_brand_image: "0",
        redirect_countdown_seconds: "5"
      }
    }

    expect(response).to redirect_to(admin_site_settings_path)
    settings = AppSetting.current
    expect(settings.reserved_shortcodes_list).to include("forbidden-code")
    expect(settings.blocked_domains_list).to eq(["bad.example"])
    expect(settings.allowed_domains_list).to eq(["good.example"])
    expect(settings.case_insensitive_shortcodes?).to be(false)
    expect(settings.filter_bot_clicks?).to be(false)
    expect(settings.footer_text).to eq("Example Lab")
    expect(settings.show_brand_image?).to be(false)
    expect(settings.redirect_countdown_seconds).to eq(5)
    expect(settings.updated_by).to eq(superadmin)
  end

  describe "footer and logo on the pages" do
    let(:footer) { %r{<footer>\s*Example Lab\s*</footer>} }

    it "shows the footer text and the app icon by default" do
      AppSetting.current.update!(footer_text: "Example Lab")
      sign_in(regular_user)

      get urls_path

      expect(response.body).to match(footer)
      expect(response.body).to include('class="brand-mark"')
    end

    it "hides the footer when its text is blank" do
      AppSetting.current.update!(footer_text: " ")
      sign_in(regular_user)

      get urls_path

      expect(response.body).not_to include("<footer")
    end

    it "shows only the site name when the logo is turned off, also on the log-in page" do
      AppSetting.current.update!(show_brand_image: false)

      get new_user_session_path
      expect(response.body).to include('class="brand-name"')
      expect(response.body).not_to include('class="brand-mark"')

      sign_in(regular_user)
      get urls_path
      expect(response.body).to include('class="brand-name"')
      expect(response.body).not_to include('class="brand-mark"')
    end
  end

  it "shows the errors and keeps the saved settings when the input is invalid" do
    AppSetting.current.update!(blocked_domains: "bad.example")
    sign_in(superadmin)

    patch admin_site_settings_path, params: {app_setting: {blocked_domains: "bücher.de"}}

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Blocked domains must use the ASCII")
    expect(AppSetting.current.blocked_domains_list).to eq(["bad.example"])
  end

  it "refuses a footer text that is too long" do
    sign_in(superadmin)

    patch admin_site_settings_path, params: {app_setting: {footer_text: "x" * 501}}

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Footer text is too long")
    expect(AppSetting.current.footer_text).to eq(AppSetting::DEFAULT_FOOTER_TEXT)
  end

  it "refuses a redirect countdown outside 0 to 60 whole seconds" do
    AppSetting.current.update!(redirect_countdown_seconds: 7)
    sign_in(superadmin)

    ["-1", "61", "2.5", ""].each do |value|
      patch admin_site_settings_path, params: {app_setting: {redirect_countdown_seconds: value}}

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Redirect countdown seconds")
    end
    expect(AppSetting.current.redirect_countdown_seconds).to eq(7)
  end
end
# rubocop:enable Metrics/BlockLength
