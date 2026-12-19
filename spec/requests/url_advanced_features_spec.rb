# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "URL advanced web features", type: :request do
  let(:user) { create(:user, confirmed_at: Time.current) }
  let(:other_user) { create(:user, confirmed_at: Time.current) }
  let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }

  before { sign_in(user) }

  describe "POST /urls via Turbo Stream" do
    it "preserves user input on validation error and renders the created row on success" do
      post urls_path,
        params: {url: {to: "https://ex ample.org", shortened: "my-code", title: "My Title", tag_list: "events"}},
        headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("must be a valid url", "my-code", "My Title", "events")

      post urls_path,
        params: {url: {to: "https://example.org/ok", shortened: "my-code", title: "My Title", tag_list: "events"}},
        headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("my-code", "My Title", "events")
    end

    it "keeps the list's filters when it draws the list again" do
      create(:url, user: user, shortened: "owned-link")
      shared = create(:url, user: other_user, shortened: "shared-link")
      UrlCollaborator.create!(url: shared, user: user, granted_by: other_user)

      post urls_path,
        params: {ownership: "shared", url: {to: "https://example.org/new", shortened: "new-link"}},
        headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("shared-link")
      expect(response.body).not_to include("owned-link")
      expect(response.body).to include('name="ownership"')
    end
  end

  describe "destination revert" do
    let(:url) { create(:url, user: user, to: "https://example.org/v1") }

    it "doesn't let someone who can't edit the link revert it" do
      someone_elses = create(:url, user: other_user, to: "https://example.org/v1")
      someone_elses.update_with_editor({to: "https://example.org/v2"}, editor: other_user)

      expect do
        post revert_url_revision_path(someone_elses, someone_elses.url_revisions.first), headers: turbo_stream
      end.to raise_error(CanCan::AccessDenied)
      expect(someone_elses.reload.to).to eq("https://example.org/v2")
    end

    it "shows an error when the old destination is blocked now" do
      url.update_with_editor({to: "https://other.example/v2"}, editor: user)
      AppSetting.current.update!(blocked_domains: "example.org")

      post revert_url_revision_path(url, url.url_revisions.first), headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("points to a blocked domain (example.org).")
      expect(url.reload.to).to eq("https://other.example/v2")
    end

    it "reverts a destination change from revision history" do
      url.update_with_editor({to: "https://example.org/v2"}, editor: user)
      revision = url.url_revisions.first

      post revert_url_revision_path(url, revision), headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(url.reload.to).to eq("https://example.org/v1")
      expect(url.url_revisions.count).to eq(2)
    end
  end

  describe "list filters" do
    it "filters the index by tag, clicks, code type, and ownership" do
      tagged = create(:url, user: user, shortened: "tagged-hit", clicks: 4, tag_list: "research")
      unused = create(:url, user: user, shortened: nil, clicks: 0)
      orphan = create(:url, user: nil, shortened: "orphan-code")

      get urls_path(tag: "research")
      expect(response.body).to include(tagged.shortened)
      expect(response.body).not_to include(unused.shortened)

      get urls_path(clicks: "zero", code_type: "auto")
      expect(response.body).to include(unused.shortened)
      expect(response.body).not_to include(tagged.shortened)

      get urls_path(ownership: "orphaned")
      expect(response.body).to include(orphan.shortened)
      expect(response.body).not_to include(tagged.shortened)

      shared = create(:url, user: other_user, shortened: "shared-hit")
      UrlCollaborator.create!(url: shared, user: user, granted_by: other_user)
      get urls_path(ownership: "owned")
      expect(response.body).to include(tagged.shortened)
      expect(response.body).not_to include(shared.shortened, orphan.shortened)
    end
  end
end
# rubocop:enable Metrics/BlockLength
