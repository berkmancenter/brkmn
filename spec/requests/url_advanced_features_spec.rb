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
