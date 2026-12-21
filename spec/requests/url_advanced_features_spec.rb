# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "URL advanced web features", type: :request do
  let(:user) { create(:user, confirmed_at: Time.current) }
  let(:other_user) { create(:user, confirmed_at: Time.current) }
  let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }

  before { sign_in(user) }

  describe "GET /urls/check_shortcode" do
    it "reports available, taken, reserved, and invalid shortcodes" do
      create(:url, shortened: "already-taken")

      get check_shortcode_urls_path(shortened: "fresh-code")
      expect(response.parsed_body).to include("available" => true, "status" => "available")

      get check_shortcode_urls_path(shortened: "already-taken")
      expect(response.parsed_body).to include("available" => false, "status" => "taken")

      get check_shortcode_urls_path(shortened: "settings")
      expect(response.parsed_body).to include("available" => false, "status" => "reserved")

      get check_shortcode_urls_path(shortened: "no spaces")
      expect(response.parsed_body).to include("available" => false, "status" => "invalid")
    end
  end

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

  describe "QR code dialog, SVG, and custom sizes" do
    let(:url) { create(:url, user: user, shortened: "qr-demo") }

    it "serves SVG, custom PNG size downloads, and Turbo Stream modal" do
      get qr_url_path(url, format: :svg, download: 1)
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/svg+xml")
      expect(response.headers["Content-Disposition"]).to include("attachment")
      expect(response.body).to include("<svg")

      get qr_url_path(url, size: 800, download: 1)
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/png")
      expect(response.headers["Content-Disposition"]).to include("brkmn-qr-qr-demo-800px.png")

      get qr_url_path(url), headers: turbo_stream
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("link_qr", "Download SVG", "Copy PNG image")
    end

    it "serves a PNG to requests that accept anything (Copy PNG image, curl)" do
      get qr_url_path(url, size: ShortUrlQrCode::DEFAULT_SIZE), headers: {"Accept" => "*/*"}

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/png")
    end
  end

  describe "ownership transfer and destination revert" do
    let(:url) { create(:url, user: user, to: "https://example.org/v1") }

    it "transfers ownership and notifies the new owner" do
      expect do
        patch url_ownership_path(url),
          params: {email: other_user.email, keep_previous_owner_as_editor: "1"}
      end.to have_enqueued_mail(UrlCollaboratorMailer, :ownership_transfer_notification)

      expect(url.reload.user).to eq(other_user)
      expect(url.collaborators).to include(user)
    end

    it "makes an editor without an email address the owner by user id" do
      UrlCollaborator.create!(url: url, user: other_user, granted_by: user)
      other_user.update_columns(email: nil)

      patch url_ownership_path(url), params: {user_id: other_user.id, keep_previous_owner_as_editor: "1"}

      expect(url.reload.user).to eq(other_user)
      expect(url.collaborators).to include(user)
    end

    it "doesn't transfer by user id to someone who is not an editor" do
      patch url_ownership_path(url), params: {user_id: other_user.id}, headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(%(action="replace" target="ownership_feedback_url_#{url.id}"))
      expect(response.body).to include("no longer an editor")
      expect(url.reload.user).to eq(user)
    end

    it "shows an error instead of crashing when the link can't be saved" do
      # An old link saved before destinations were validated.
      url.update_columns(to: "ftp://example.org/file")

      patch url_ownership_path(url), params: {email: other_user.email}, headers: turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Ownership could not be transferred")
      expect(url.reload.user).to eq(user)
    end

    it "reports an unknown email and the current owner" do
      patch url_ownership_path(url), params: {email: "nobody@example.org"}, headers: turbo_stream
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("No user was found with that email address.")

      patch url_ownership_path(url), params: {email: user.email}, headers: turbo_stream
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("That user already owns this link.")

      expect(url.reload.user).to eq(user)
    end

    it "keeps the dialog open for a superadmin, who can still transfer the link" do
      user.update!(superadmin: true)
      someone_elses = create(:url, user: other_user)
      new_owner = create(:user)

      patch url_ownership_path(someone_elses), params: {email: new_owner.email}, headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(target="ownership_url_#{someone_elses.id}"))
      expect(response.body).to include(%(target="ownership_feedback_url_#{someone_elses.id}"))
      expect(response.body).to include(new_owner.email)
      expect(someone_elses.reload.user).to eq(new_owner)
    end

    it "takes the previous owner back to the list they opened the dialog from" do
      list = urls_url(page: 2, sort: "clicks")

      patch url_ownership_path(url), params: {email: other_user.email}, headers: turbo_stream.merge("Referer" => list)

      expect(response).to redirect_to(list)
      expect(flash[:notice]).to eq("#{other_user.email} is now the owner of this link.")
    end

    it "takes the previous owner from the ownership page to the list, they can't open it any more" do
      patch url_ownership_path(url),
        params: {email: other_user.email},
        headers: {"Referer" => edit_url_ownership_url(url)}

      expect(response).to redirect_to(urls_path)
      expect(url.reload.user).to eq(other_user)
    end

    it "shows an error on the ownership page without JavaScript" do
      patch url_ownership_path(url),
        params: {email: "nobody@example.org"},
        headers: {"Referer" => edit_url_ownership_url(url)}

      expect(response).to redirect_to(edit_url_ownership_url(url))
      expect(flash[:error]).to eq("No user was found with that email address.")
      expect(flash[:modal_error]).to be_nil
    end

    it "doesn't let an editor transfer ownership" do
      someone_elses = create(:url, user: other_user)
      UrlCollaborator.create!(url: someone_elses, user: user, granted_by: other_user)

      expect do
        patch url_ownership_path(someone_elses), params: {email: user.email}
      end.to raise_error(CanCan::AccessDenied)
      expect(someone_elses.reload.user).to eq(other_user)
    end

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
      expect(response.body).to include(%(action="replace" target="history_feedback_url_#{url.id}"))
      expect(response.body).to include(%(action="replace" target="revisions_url_#{url.id}"))
      expect(url.reload.to).to eq("https://example.org/v1")
      expect(url.url_revisions.count).to eq(2)
    end
  end

  describe "bulk CSV import and list filters" do
    it "imports CSV lines and serves the sample template" do
      get bulk_template_urls_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("to,shortened,title,note,tags")

      post bulk_urls_path, params: {csv_text: "to,shortened,tags\nhttps://example.org/a,bulk-a,events\n"}
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Imported 1 link")
      expect(Url.find_by!(shortened: "bulk-a").tag_names).to eq(["events"])
    end

    it "imports an uploaded CSV file and keeps its accents" do
      csv = "\uFEFFto,shortened,title\nhttps://example.org/upload,upload-row,Café Zürich\n"
      upload = Rack::Test::UploadedFile.new(StringIO.new(csv), "text/csv", original_filename: "links.csv")

      post bulk_urls_path, params: {csv_file: upload}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Imported 1 link")
      expect(Url.find_by!(shortened: "upload-row").title).to eq("Café Zürich")
    end

    it "shows an error for empty input and a broken CSV" do
      post bulk_urls_path, params: {csv_text: "  \n "}
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Provide at least one URL to import.")

      post bulk_urls_path, params: {csv_text: "to,title\n\"https://example.org/a,unclosed\n"}
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Could not read CSV")

      expect(Url.count).to eq(0)
    end

    it "rejects an oversized upload without reading it all into the form" do
      stub_const("BulkUrlImporter::MAX_CSV_BYTES", 20)
      upload = Rack::Test::UploadedFile.new(StringIO.new("x" * 30), "text/csv", original_filename: "large.csv")

      post bulk_urls_path, params: {csv_file: upload}

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("CSV input must not exceed")
      expect(response.body).not_to include("x" * 21)
    end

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
