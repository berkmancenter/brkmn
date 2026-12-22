# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "Redirector analytics and public preview", type: :request do
  let(:owner) { create(:user) }
  let!(:url) do
    create(
      :url,
      user: owner,
      shortened: "SpringTalk",
      to: "https://events.example.org/spring-talk",
      title: "Spring Talk",
      note: "Open to the public",
      tag_list: "events, talks"
    )
  end

  describe "link preview pages" do
    it "shows destination details on /preview/<code> without counting a click or leaking owner email" do
      get "/preview/SpringTalk"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("events.example.org", "https://events.example.org/spring-talk", "Spring Talk")
      expect(response.body).not_to include(owner.email)
      expect(url.reload.clicks).to eq(0)
      expect(url.last_clicked_at).to be_nil
    end

    it "shows the note and tags only to signed-in users" do
      get "/preview/SpringTalk"
      expect(response.body).not_to include("Open to the public", "talks")

      sign_in(create(:user))
      get "/preview/SpringTalk"
      expect(response.body).to include("Open to the public", "talks")
    end

    it "also supports the /<code>+ shorthand" do
      get "/SpringTalk+"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("https://events.example.org/spring-talk")
      expect(url.reload.clicks).to eq(0)
    end

    it "returns 404 for unknown preview codes" do
      get "/preview/does-not-exist"
      expect(response).to have_http_status(:not_found)

      get "/does-not-exist+"
      expect(response).to have_http_status(:not_found)
    end
  end

  it "redirects browsers at once by default, the countdown is off" do
    get "/SpringTalk", headers: {"User-Agent" => "Mozilla/5.0 Firefox/130.0", "Accept" => "text/html,*/*;q=0.8"}

    expect(AppSetting.current.redirect_countdown_seconds).to eq(0)
    expect(response).to redirect_to("https://events.example.org/spring-talk")
    expect(url.reload.clicks).to eq(1)
  end

  describe "redirect page with a countdown" do
    let(:browser) { {"User-Agent" => "Mozilla/5.0 Firefox/130.0", "Accept" => "text/html,*/*;q=0.8"} }
    let(:doc) { response.parsed_body }

    # A superadmin turned the countdown on
    before { AppSetting.current.update!(redirect_countdown_seconds: 10) }

    it "shows browsers where the link leads, counts down from the setting and counts the click" do
      get "/SpringTalk", headers: browser

      expect(response).to have_http_status(:ok)
      expect(doc.at_css("body")["class"].split).to include("redirect-page")
      countdown = doc.at_css("[data-controller='redirect-countdown']")
      expect(countdown["data-redirect-countdown-url-value"]).to eq("https://events.example.org/spring-talk")
      expect(countdown["data-redirect-countdown-seconds-value"]).to eq("10")
      expect(doc.at_css(".link-redirect__lead").text.squish)
        .to eq("Taking you to events.example.org in 10 seconds.")
      go_now = doc.at_css("a.link-redirect__go")
      expect(go_now.text).to eq("Go now")
      expect(go_now["href"]).to eq("https://events.example.org/spring-talk")
      expect(doc.at_css(".link-preview__title").text).to eq("Spring Talk")
      expect(doc.at_css(".link-preview__meta")).to be_nil
      expect(response.body).not_to include(owner.email, "Open to the public")
      expect(url.reload.clicks).to eq(1)
    end

    it "goes on by itself without JavaScript, after the same seconds" do
      AppSetting.current.update!(redirect_countdown_seconds: 1)

      get "/SpringTalk", headers: browser

      expect(response.body).to match(
        %r{<noscript>\s*<meta http-equiv="refresh" content="1;url=https://events.example.org/spring-talk">\s*</noscript>}
      )
      expect(doc.at_css(".link-redirect__lead").text.squish).to include("in 1 second.")
    end

    it "redirects at once when the countdown is 0" do
      AppSetting.current.update!(redirect_countdown_seconds: 0)

      get "/SpringTalk", headers: browser

      expect(response).to redirect_to("https://events.example.org/spring-talk")
      expect(url.reload.clicks).to eq(1)
    end

    it "redirects bots, HEAD checks and clients that don't ask for HTML at once" do
      get "/SpringTalk", headers: {"User-Agent" => "Slackbot-LinkExpanding 1.0", "Accept" => "text/html"}
      expect(response).to redirect_to("https://events.example.org/spring-talk")

      head "/SpringTalk", headers: browser
      expect(response).to redirect_to("https://events.example.org/spring-talk")

      get "/SpringTalk", headers: {"User-Agent" => "curl/8.5.0", "Accept" => "*/*"}
      expect(response).to redirect_to("https://events.example.org/spring-talk")

      expect(url.reload).to have_attributes(clicks: 1, bot_clicks: 2)
    end

    it "keeps the preview page without a countdown" do
      get "/SpringTalk+", headers: browser

      expect(doc.at_css("[data-controller='redirect-countdown']")).to be_nil
      expect(doc.at_css("body")["class"].split).not_to include("redirect-page")
      expect(doc.at_css("a.link-preview__continue").text).to eq("Continue to destination")
      expect(doc.at_css(".link-preview__meta").text.squish).to start_with("Created ")
      expect(url.reload.clicks).to eq(0)
    end
  end

  describe "click stats, bot filtering, and coarse referrers" do
    it "records daily clicks, last_clicked_at, and coarse referrer hosts for human visits" do
      get "/SpringTalk", headers: {
        "User-Agent" => "Mozilla/5.0 Chrome/128.0.0.0",
        "Referer" => "https://www.LinkedIn.com/feed/update/12345?tracking=abc"
      }
      get "/SpringTalk", headers: {"User-Agent" => "Mozilla/5.0 Firefox/130.0"}

      url.reload
      expect(url.clicks).to eq(2)
      expect(url.bot_clicks).to eq(0)
      expect(url.last_clicked_at).to be_present

      daily = url.url_daily_clicks.find_by!(clicked_on: Time.current.utc.to_date)
      expect(daily).to have_attributes(clicks: 2, bot_clicks: 0)

      referrers = url.url_referrer_clicks.pluck(:referrer_domain, :clicks).to_h
      expect(referrers).to eq("linkedin.com" => 1, "direct" => 1)
    end

    it "still opens the link and counts a direct click for a malformed or non-web Referer" do
      ["http://[broken", "not a url", "android-app://com.example.app/"].each do |referer|
        get "/SpringTalk", headers: {"User-Agent" => "Mozilla/5.0 Firefox/130.0", "Referer" => referer}
        expect(response).to redirect_to("https://events.example.org/spring-talk")
      end

      expect(url.reload.clicks).to eq(3)
      expect(url.url_referrer_clicks.pluck(:referrer_domain, :clicks).to_h).to eq("direct" => 3)
    end

    it "counts new referrer hosts as other after the limit for a link" do
      stub_const("UrlReferrerClick::MAX_DOMAINS_PER_URL", 2)
      browser = "Mozilla/5.0 Firefox/130.0"

      %w[one.example two.example three.example two.example].each do |host|
        get "/SpringTalk", headers: {"User-Agent" => browser, "Referer" => "https://#{host}/page"}
      end

      referrers = url.url_referrer_clicks.pluck(:referrer_domain, :clicks).to_h
      expect(referrers).to eq("one.example" => 1, "two.example" => 2, "other" => 1)
    end

    it "separates bot and link-preview hits from human clicks when bot filtering is enabled" do
      get "/SpringTalk", headers: {"User-Agent" => "Slackbot-LinkExpanding 1.0"}
      head "/SpringTalk"

      url.reload
      expect(url.clicks).to eq(0)
      expect(url.bot_clicks).to eq(2)
      expect(url.last_clicked_at).to be_nil

      daily = url.url_daily_clicks.find_by!(clicked_on: Time.current.utc.to_date)
      expect(daily).to have_attributes(clicks: 0, bot_clicks: 2)
      expect(url.url_referrer_clicks).to be_empty
    end

    it "counts bot hits as regular clicks when bot filtering is disabled" do
      AppSetting.current.update!(filter_bot_clicks: false)

      get "/SpringTalk", headers: {"User-Agent" => "Slackbot-LinkExpanding 1.0"}

      url.reload
      expect(url.clicks).to eq(1)
      expect(url.bot_clicks).to eq(0)
    end

    it "looks codes up case-insensitively by default, and only exactly when turned off" do
      get "/springtalk"
      expect(response).to redirect_to("https://events.example.org/spring-talk")

      AppSetting.current.update!(case_insensitive_shortcodes: false)
      get "/springtalk"
      expect(response).to have_http_status(:not_found)
    end
  end
end
# rubocop:enable Metrics/BlockLength
