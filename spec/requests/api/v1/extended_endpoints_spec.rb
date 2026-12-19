# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "API v1 extended endpoints", type: :request do
  let(:owner) { create(:user, confirmed_at: Time.current) }
  let(:colleague) { create(:user, confirmed_at: Time.current) }
  let(:secret) { ApiToken.generate_secret }
  let(:access_level) { :read_write }
  let!(:token) { create(:api_token, user: owner, secret: secret, access_level: access_level) }
  let(:headers) { api_headers(secret) }

  describe "metadata, tags, filters, and SVG QR" do
    it "creates, updates, filters by tag/clicks/code_type/ownership, and serves SVG QR codes" do
      post api_v1_urls_path,
        params: {
          url: {
            to: "https://example.org/guide",
            shortened: "api-meta",
            title: "API Guide",
            note: "Team documentation",
            tags: ["Docs", "API v1"]
          }
        },
        headers: headers,
        as: :json

      expect(response).to have_http_status(:created)
      url_id = json["url"]["id"]
      expect(json["url"]).to include(
        "title" => "API Guide",
        "note" => "Team documentation",
        "tags" => %w[api-v1 docs],
        "bot_clicks" => 0,
        "preview_url" => preview_shortened_url("api-meta")
      )

      patch api_v1_url_path(url_id),
        params: {url: {title: "Updated Guide", tags: ["docs"]}},
        headers: headers,
        as: :json
      expect(response).to have_http_status(:ok)
      expect(json["url"]).to include("title" => "Updated Guide", "tags" => ["docs"])

      get api_v1_urls_path(tag: "docs", clicks: "zero", code_type: "custom", ownership: "owned"), headers: headers
      expect(response).to have_http_status(:ok)
      expect(json["urls"].pluck("id")).to eq([url_id])

      get qr_api_v1_url_path(url_id, format: "svg"), headers: {"Authorization" => "Bearer #{secret}"}
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/svg+xml")
      expect(response.body).to include("<svg")
    end
  end

  describe "POST /api/v1/urls/bulk" do
    it "creates valid rows and reports invalid ones" do
      post bulk_api_v1_urls_path,
        params: {
          urls: [
            {to: "https://example.org/1", shortened: "bulk-api-1", title: "One", tags: ["batch"]},
            {to: "https://ex ample.org", shortened: "bulk-api-bad"}
          ]
        },
        headers: headers,
        as: :json

      expect(response).to have_http_status(:ok)
      expect(json["meta"]).to eq("total" => 2, "created" => 1, "failed" => 1)
      expect(json["results"][0]["status"]).to eq("created")
      expect(json["results"][0]["url"]["shortened"]).to eq("bulk-api-1")
      expect(json["results"][1]["status"]).to eq("error")
      expect(json["results"][1]["errors"]["to"]).to include("must be a valid url")
    end

    it "rejects a payload that is not a list and batches over the limit" do
      post bulk_api_v1_urls_path, params: {urls: "https://example.org/1"}, headers: headers, as: :json
      expect(response).to have_http_status(:bad_request)
      expect(json["error"]["code"]).to eq("bad_request")

      stub_const("BulkUrlImporter::MAX_ITEMS", 2)
      items = Array.new(3) { |i| {to: "https://example.org/#{i}"} }
      expect do
        post bulk_api_v1_urls_path, params: {urls: items}, headers: headers, as: :json
      end.not_to change(Url, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(
        "code" => "validation_failed",
        "message" => "At most 2 URLs can be imported at once."
      )
    end
  end

  describe "GET /api/v1/urls/:id/stats" do
    it "returns daily click series and top referrers" do
      url = create(:url, user: owner, shortened: "stats-test")
      get "/stats-test", headers: {"User-Agent" => "Mozilla/5.0 Chrome/128.0", "Referer" => "https://news.example.org/story"}
      get "/stats-test", headers: {"User-Agent" => "Slackbot-LinkExpanding 1.0"}

      get stats_api_v1_url_path(url, days: 7), headers: headers

      expect(response).to have_http_status(:ok)
      expect(json["stats"]).to include("clicks" => 1, "bot_clicks" => 1, "days" => 7)
      expect(json["stats"]["daily_clicks"].size).to eq(7)
      expect(json["stats"]["referrers"]).to eq([{"domain" => "news.example.org", "clicks" => 1}])
    end
  end

  describe "collaborators, ownership transfer, and revisions" do
    let!(:url) { create(:url, user: owner, to: "https://example.org/v1") }

    it "lists, adds, and removes collaborators" do
      post api_v1_url_collaborators_path(url), params: {email: colleague.email}, headers: headers, as: :json
      expect(response).to have_http_status(:created)
      collab_id = json["collaborator"]["id"]

      get api_v1_url_collaborators_path(url), headers: headers
      expect(response).to have_http_status(:ok)
      expect(json["owner"]["email"]).to eq(owner.email)
      expect(json["collaborators"].map { |c| c["user"]["email"] }).to eq([colleague.email])

      delete api_v1_url_collaborator_path(url, collab_id), headers: headers
      expect(response).to have_http_status(:no_content)
      expect(url.reload.collaborators).to be_empty
    end

    it "transfers ownership and keeps previous owner as editor" do
      patch api_v1_url_ownership_path(url),
        params: {email: colleague.email, keep_previous_owner_as_editor: true},
        headers: headers,
        as: :json

      expect(response).to have_http_status(:ok)
      expect(json["url"]["owner"]["email"]).to eq(colleague.email)
      expect(json["url"]["owned_by_you"]).to be(false)
      expect(url.reload.collaborators).to include(owner)
    end

    it "lists revisions and reverts a destination" do
      url.update_with_editor({to: "https://example.org/v2"}, editor: owner)

      get api_v1_url_revisions_path(url), headers: headers
      expect(response).to have_http_status(:ok)
      expect(json["revisions"].size).to eq(1)
      revision_id = json["revisions"].first["id"]

      post revert_api_v1_url_revision_path(url, revision_id), headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(json["url"]["to"]).to eq("https://example.org/v1")
      expect(url.reload.url_revisions.count).to eq(2)
    end

    it "reports a revert to a destination that is blocked now" do
      url.update_with_editor({to: "https://other.example/v2"}, editor: owner)
      AppSetting.current.update!(blocked_domains: "example.org")

      post revert_api_v1_url_revision_path(url, url.url_revisions.first), headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]["details"]["to"]).to include("points to a blocked domain (example.org).")
      expect(url.reload.to).to eq("https://other.example/v2")
    end
  end

  describe "ownership transfer errors" do
    let!(:url) { create(:url, user: owner) }

    it "reports a missing email, an unknown user, and the current owner" do
      patch api_v1_url_ownership_path(url), params: {}, headers: headers, as: :json
      expect(response).to have_http_status(:bad_request)

      patch api_v1_url_ownership_path(url), params: {email: "nobody@example.org"}, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]["details"]["email"]).to eq(["No user was found with that email address."])

      patch api_v1_url_ownership_path(url), params: {email: owner.email.upcase}, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]["details"]["email"]).to eq(["That user already owns this link."])

      expect(url.reload.user).to eq(owner)
    end

    it "reports a link that doesn't pass the validations of today" do
      url.update_columns(to: "ftp://example.org/file")

      patch api_v1_url_ownership_path(url), params: {email: colleague.email}, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]["message"]).to start_with("Ownership could not be transferred")
      expect(json["error"]["details"]["to"]).to include("must be a valid url")
      expect(url.reload.user).to eq(owner)
    end

    it "accepts the nested ownership object and can drop the previous owner" do
      patch api_v1_url_ownership_path(url),
        params: {ownership: {email: colleague.email, keep_previous_owner_as_editor: false}},
        headers: headers,
        as: :json

      expect(response).to have_http_status(:ok)
      expect(url.reload.user).to eq(colleague)
      expect(url.collaborators).to be_empty
    end
  end

  describe "collaborator errors" do
    let!(:url) { create(:url, user: owner) }

    it "reports a missing email, an unknown user, and the owner" do
      post api_v1_url_collaborators_path(url), params: {}, headers: headers, as: :json
      expect(response).to have_http_status(:bad_request)

      post api_v1_url_collaborators_path(url), params: {email: "nobody@example.org"}, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]["details"]["email"]).to eq(["No user was found with that email address."])

      post api_v1_url_collaborators_path(url), params: {email: owner.email}, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]["details"]["email"]).to eq(["The owner already has full access to this link."])

      expect(url.reload.collaborators).to be_empty
    end

    it "answers 200 without a second email for someone who is already an editor" do
      UrlCollaborator.create!(url: url, user: colleague, granted_by: owner)

      expect do
        post api_v1_url_collaborators_path(url),
          params: {collaborator: {email: colleague.email}},
          headers: headers,
          as: :json
      end.not_to have_enqueued_mail(UrlCollaboratorMailer, :grant_notification)

      expect(response).to have_http_status(:ok)
      expect(url.reload.url_collaborators.count).to eq(1)
    end

    it "approves the pending access request of the person it adds" do
      access_request = UrlAccessRequest.create!(url: url, user: colleague)

      post api_v1_url_collaborators_path(url), params: {email: colleague.email}, headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(access_request.reload).to be_approved
      expect(access_request.resolved_by).to eq(owner)
    end
  end

  describe "permissions" do
    let!(:url) { create(:url, user: colleague, to: "https://example.org/v1") }

    before { url.update_with_editor({to: "https://example.org/v2"}, editor: colleague) }

    it "lets an editor revert, but not transfer ownership or share the link" do
      UrlCollaborator.create!(url: url, user: owner, granted_by: colleague)

      patch api_v1_url_ownership_path(url), params: {email: owner.email}, headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)

      post api_v1_url_collaborators_path(url), params: {email: create(:user).email}, headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)

      post revert_api_v1_url_revision_path(url, url.url_revisions.first), headers: headers, as: :json
      expect(response).to have_http_status(:ok)

      expect(url.reload.user).to eq(colleague)
      expect(url.to).to eq("https://example.org/v1")
    end

    it "refuses revisions and collaborators to someone who can't edit the link" do
      get api_v1_url_revisions_path(url), headers: headers
      expect(response).to have_http_status(:forbidden)

      post revert_api_v1_url_revision_path(url, url.url_revisions.first), headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)

      get api_v1_url_collaborators_path(url), headers: headers
      expect(response).to have_http_status(:forbidden)

      patch api_v1_url_ownership_path(url), params: {email: owner.email}, headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)

      expect(url.reload.to).to eq("https://example.org/v2")
      expect(url.user).to eq(colleague)
    end
  end

  describe "with a read-only token" do
    let(:access_level) { :read_only }
    let!(:url) { create(:url, user: owner, to: "https://example.org/v1") }

    before { url.update_with_editor({to: "https://example.org/v2"}, editor: owner) }

    it "refuses bulk import, ownership transfer, revert, and collaborator changes" do
      collaboration = UrlCollaborator.create!(url: url, user: colleague, granted_by: owner)

      post bulk_api_v1_urls_path, params: {urls: [{to: "https://example.org/new"}]}, headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)
      expect(json["error"]["code"]).to eq("insufficient_scope")

      patch api_v1_url_ownership_path(url), params: {email: colleague.email}, headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)

      post revert_api_v1_url_revision_path(url, url.url_revisions.first), headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)

      post api_v1_url_collaborators_path(url), params: {email: create(:user).email}, headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)

      delete api_v1_url_collaborator_path(url, collaboration), headers: headers
      expect(response).to have_http_status(:forbidden)

      expect(Url.count).to eq(1)
      expect(url.reload).to have_attributes(user: owner, to: "https://example.org/v2")
      expect(url.collaborators).to eq([colleague])
    end

    it "still reads revisions and collaborators" do
      get api_v1_url_revisions_path(url), headers: headers
      expect(response).to have_http_status(:ok)

      get api_v1_url_collaborators_path(url), headers: headers
      expect(response).to have_http_status(:ok)
    end
  end
end
# rubocop:enable Metrics/BlockLength
