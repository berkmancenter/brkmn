# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "Url extended model behavior", type: :model do
  let(:owner) { create(:user) }
  let(:editor) { create(:user) }

  describe "configurable site rules" do
    it "enforces configurable reserved shortcodes, domain blocklist/allowlist, and case-insensitive mode" do
      AppSetting.current.update!(
        reserved_shortcodes: "sidekiq\nsettings\npreview\ncustom-reserved",
        blocked_domains: "blocked.example",
        allowed_domains: "allowed.example",
        case_insensitive_shortcodes: true
      )

      expect(Url.new(to: "https://allowed.example/ok", shortened: "custom-reserved")).not_to be_valid
      expect(Url.new(to: "https://sub.blocked.example/x")).not_to be_valid
      expect(Url.new(to: "https://other.example/x")).not_to be_valid

      created = Url.create!(to: "https://sub.allowed.example/page", shortened: "Spring")
      expect(Url.new(to: "https://allowed.example/other", shortened: "spring")).not_to be_valid
      expect(Url.find_for_redirect("SPRING")).to eq(created)
    end

    it "rejects percent-encoded hosts that would get past the blocklist" do
      AppSetting.current.update!(blocked_domains: "evil.com")

      url = Url.new(to: "https://%65vil.com/phish")

      expect(url).not_to be_valid
      expect(url.errors[:to]).to include("must be a valid url")
    end
  end
end
# rubocop:enable Metrics/BlockLength
