# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "Url extended model behavior", type: :model do
  let(:owner) { create(:user) }
  let(:editor) { create(:user) }

  describe "titles, notes, tags, and search/filtering" do
    it "normalizes tags and searches across title, note, and tags" do
      url = Url.create!(
        to: "https://example.org/doc",
        shortened: "meta-link",
        title: "Annual Fellowship Guide",
        note: "Shared with incoming fellows",
        tag_list: "Research, Spring 2026, research",
        user: owner
      )

      expect(url.reload.tag_names).to eq(%w[research spring-2026])
      expect(Url.search("Fellowship")).to include(url)
      expect(Url.search("incoming")).to include(url)
      expect(Url.search("spring-2026")).to include(url)
      expect(Url.tagged_with("Spring 2026")).to include(url)
    end

    it "filters by clicks, code type, and ownership" do
      custom_clicked = create(:url, user: owner, shortened: "custom-hit", clicks: 5)
      auto_zero = create(:url, user: owner, shortened: nil, clicks: 0)
      shared = create(:url, user: create(:user), shortened: "shared-one")
      UrlCollaborator.create!(url: shared, user: owner, granted_by: shared.user)
      orphan = create(:url, user: nil, shortened: "orphan-one")

      expect(Url.by_clicks_filter("zero")).to contain_exactly(auto_zero, shared, orphan)
      expect(Url.by_clicks_filter("positive")).to contain_exactly(custom_clicked)
      expect(Url.by_code_type("auto")).to contain_exactly(auto_zero)
      expect(Url.by_code_type("custom")).to include(custom_clicked, shared, orphan)
      expect(Url.owned_by_user(owner)).to contain_exactly(custom_clicked, auto_zero)
      expect(Url.shared_with_user(owner)).to contain_exactly(shared)
      expect(Url.orphaned).to contain_exactly(orphan)
    end
  end

  describe "tag limits" do
    it "allows at most 20 tags of at most 50 characters, and creates no tags when invalid" do
      url = build(:url, user: owner)

      url.tag_names = (1..21).map { |i| "tag-#{i}" }
      expect { url.save }.not_to change(Tag, :count)
      expect(url.errors[:tags]).to include("can have at most 20 tags")

      url.tag_names = ["a" * 51]
      expect(url).not_to be_valid
      expect(url.errors[:tags]).to include("must be 50 characters or fewer")

      url.tag_names = (1..20).map { |i| "tag-#{i}" }
      expect(url.save).to be(true)
      expect(url.reload.tags.count).to eq(20)
    end
  end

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
