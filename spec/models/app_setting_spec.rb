# frozen_string_literal: true

require "rails_helper"

RSpec.describe AppSetting, type: :model do
  describe ".current" do
    it "returns the singleton record with default reserved shortcodes" do
      settings = described_class.current

      expect(settings).to be_persisted
      expect(settings.reserved_shortcodes_list).to include("sidekiq", "settings", "preview", ".", "..")
      expect(settings.case_insensitive_shortcodes?).to be(true)
      expect(settings.filter_bot_clicks?).to be(true)
      # No redirect page, short links redirect at once
      expect(settings.redirect_countdown_seconds).to eq(0)
    end

    it "uses the defaults when a boolean env var is set but empty" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("FILTER_BOT_CLICKS").and_return("")
      allow(ENV).to receive(:[]).with("CASE_INSENSITIVE_SHORTCODES").and_return("")

      settings = described_class.current

      expect(settings).to be_persisted
      expect(settings.filter_bot_clicks?).to be(true)
      expect(settings.case_insensitive_shortcodes?).to be(true)
    end

    it "keeps codes case-sensitive when the env var turns it off" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("CASE_INSENSITIVE_SHORTCODES").and_return("false")

      expect(described_class.current.case_insensitive_shortcodes?).to be(false)
    end
  end

  describe "footer and logo" do
    it "shows the default footer text and the logo" do
      settings = described_class.current

      expect(settings.footer_text).to eq(AppSetting::DEFAULT_FOOTER_TEXT)
      expect(settings.show_brand_image?).to be(true)
    end

    it "takes the footer text from FOOTER_TEXT" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("FOOTER_TEXT", AppSetting::DEFAULT_FOOTER_TEXT).and_return(" Example Lab ")

      expect(described_class.current.footer_text).to eq("Example Lab")
    end
  end

  describe "#reserved_shortcode?" do
    it "always reserves the system codes, also when the list doesn't have them" do
      settings = described_class.current
      settings.update!(reserved_shortcodes: "custom-code")

      expect(settings.reserved_shortcode?("custom-code")).to be(true)
      expect(settings.reserved_shortcode?("Sidekiq")).to be(true)
      expect(settings.reserved_shortcode?("settings")).to be(true)
      expect(settings.reserved_shortcode?("..")).to be(true)
      expect(settings.reserved_shortcode?("free-code")).to be(false)
    end
  end

  describe "domain blocklist and allowlist" do
    let(:settings) do
      described_class.current.tap do |s|
        s.update!(
          blocked_domains: "spam.example\nhttps://evil.test/path",
          allowed_domains: "harvard.edu, example.org"
        )
      end
    end

    it "matches exact domains and subdomains for the blocklist" do
      expect(settings.domain_blocked?("spam.example")).to be(true)
      expect(settings.domain_blocked?("sub.spam.example")).to be(true)
      expect(settings.domain_blocked?("evil.test")).to be(true)
      expect(settings.domain_blocked?("notspam.example")).to be(false)
    end

    it "matches exact domains and subdomains for the allowlist" do
      expect(settings.domain_allowed?("harvard.edu")).to be(true)
      expect(settings.domain_allowed?("cyber.harvard.edu")).to be(true)
      expect(settings.domain_allowed?("example.org")).to be(true)
      expect(settings.domain_allowed?("other.net")).to be(false)
    end

    it "rejects Unicode domains, which no destination host could match" do
      expect(settings.update(blocked_domains: "bücher.de")).to be(false)
      expect(settings.errors[:blocked_domains]).to be_present
      expect(settings.update(blocked_domains: "xn--bcher-kva.de")).to be(true)
    end

    it "allows any domain when the allowlist is blank" do
      settings.update!(allowed_domains: "")
      expect(settings.domain_allowed?("anywhere.example.net")).to be(true)
    end
  end
end
