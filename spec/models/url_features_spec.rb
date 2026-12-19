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

  describe "destination revision history and revert" do
    it "records revisions on destination edits and restores previous destinations" do
      url = create(:url, user: owner, to: "https://example.org/v1")

      expect(url.update_with_editor({to: "https://example.org/v2"}, editor: editor)).to be(true)
      expect(url.url_revisions.count).to eq(1)
      revision = url.url_revisions.first
      expect(revision).to have_attributes(
        previous_to: "https://example.org/v1",
        new_to: "https://example.org/v2",
        edited_by: editor
      )

      expect(url.revert_to_revision!(revision, editor: owner)).to be(true)
      expect(url.reload.to).to eq("https://example.org/v1")
      expect(url.url_revisions.count).to eq(2)
      expect(url.url_revisions.recent.first).to have_attributes(
        previous_to: "https://example.org/v2",
        new_to: "https://example.org/v1",
        edited_by: owner
      )
    end
  end

  describe "ownership transfer" do
    it "transfers ownership, removes new owner from collaborators, and keeps previous owner as editor" do
      url = create(:url, user: owner)
      UrlCollaborator.create!(url: url, user: editor, granted_by: owner)

      previous = url.transfer_ownership_to!(editor, by: owner, keep_previous_owner_as_editor: true)

      expect(previous).to eq(owner)
      expect(url.reload.user).to eq(editor)
      expect(url.collaborators).to contain_exactly(owner)
    end

    it "approves a pending access request from the new owner during transfer" do
      url = create(:url, user: owner)
      requester = create(:user)
      pending_request = UrlAccessRequest.create!(url: url, user: requester)

      url.transfer_ownership_to!(requester, by: owner, keep_previous_owner_as_editor: false)

      expect(url.reload.user).to eq(requester)
      expect(url.collaborators).to be_empty
      expect(pending_request.reload).to be_approved
    end

    it "transfers a link whose domain was blocked after it was saved" do
      url = create(:url, user: owner, to: "https://example.com/old-page")
      AppSetting.current.update!(allowed_domains: "harvard.edu")

      url.transfer_ownership_to!(editor, by: owner)

      expect(url.reload.user).to eq(editor)
      expect(url.update(title: "Still editable")).to be(true)
      expect(url.update(to: "https://example.com/new-page")).to be(false)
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
