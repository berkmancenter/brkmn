# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "Urls", type: :request do
  let(:user) { create(:user) }

  before do
    sign_in(user)
  end

  describe "POST /urls" do
    it "creates a URL for the signed-in user" do
      expect do
        post urls_path, params: {url: {to: "https://example.org/new-page", shortened: "new-page"}}
      end.to change(Url, :count).by(1)

      url = Url.last
      expect(url.user).to eq(user)
      expect(url.to).to eq("https://example.org/new-page")
      expect(url.shortened).to eq("new-page")
      expect(response).to redirect_to(urls_path)
    end

    it "rejects a request without url params instead of failing" do
      expect do
        post urls_path, params: {to: "https://example.org"}
      end.not_to change(Url, :count)

      expect(response).to have_http_status(:bad_request)
    end

    it "does not accept a destination without a host" do
      expect do
        post urls_path, params: {url: {to: "https://", shortened: ""}}
      end.not_to change(Url, :count)

      expect(flash[:error]).to include("must be a valid url")
    end

    it "shows an error when another request took the code at the same time" do
      allow_any_instance_of(Url).to receive(:save).and_raise(ActiveRecord::RecordNotUnique)

      post urls_path, params: {url: {to: "https://example.org", shortened: "taken"}}

      expect(flash[:error]).to include("(taken) is already in use")
      expect(response).to redirect_to(urls_path)
    end

    it "redirects with an error without creating an invalid URL" do
      expect do
        post urls_path, params: {url: {to: "https://ex ample.org", shortened: "bad-url"}}
      end.not_to change(Url, :count)

      expect(flash[:error]).to include("must be a valid url")
      expect(response).to redirect_to(urls_path)
    end

    # The short code, title, note and tags are folded away in the form
    context "with the optional fields of the form" do
      let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }

      def optional_fields
        Nokogiri::HTML5(response.body).at_css("details.add-form__details")
      end

      it "folds them away on the page" do
        get urls_path

        expect(optional_fields["open"]).to be_nil
        expect(optional_fields.at_css("summary").text).to eq("Optional short code, title, note & tags")
        expect(optional_fields.at_css("input#url_shortened")).to be_present
      end

      it "keeps them open when the form comes back with a custom code" do
        post urls_path, params: {url: {to: "https://ex ample.org", shortened: "kept-code"}}, headers: turbo_stream

        expect(response).to have_http_status(:unprocessable_content)
        expect(optional_fields["open"]).not_to be_nil
        expect(optional_fields.at_css("input#url_shortened")["value"]).to eq("kept-code")
      end

      it "opens them when the custom code is the error" do
        create(:url, shortened: "taken-code")

        post urls_path, params: {url: {to: "https://example.org", shortened: "taken-code"}}, headers: turbo_stream

        expect(response.body).to include("(taken-code) is already in use")
        expect(optional_fields["open"]).not_to be_nil
      end

      it "keeps them folded when only the destination is wrong" do
        post urls_path, params: {url: {to: "https://ex ample.org", shortened: ""}}, headers: turbo_stream

        expect(response).to have_http_status(:unprocessable_content)
        expect(optional_fields["open"]).to be_nil
      end

      it "folds them again in the empty form after a link was created" do
        post urls_path,
          params: {url: {to: "https://example.org", shortened: "new-code", title: "New"}},
          headers: turbo_stream

        expect(Url.find_by(shortened: "new-code")).to be_present
        expect(optional_fields["open"]).to be_nil
      end
    end
  end

  describe "PATCH /urls/:id" do
    let(:url) { create(:url, user: user, to: "https://example.org/original") }

    it "updates the destination URL" do
      patch url_path(url), params: {url: {to: "https://example.org/updated"}}

      expect(response).to redirect_to(urls_path)
      expect(url.reload.to).to eq("https://example.org/updated")
      expect(url.last_edited_by).to eq(user)
      expect(url.last_edited_at).to be_present
    end

    context "from the edit dialog" do
      let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }

      it "loads the form as a dialog into the link's row" do
        get edit_url_path(url), headers: turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include(%(action="update" target="edit_dialog_url_#{url.id}"))
        expect(response.body).to include("<dialog", %(value="https://example.org/original"))
      end

      it "replaces the row after saving, which closes the dialog" do
        patch url_path(url), params: {url: {to: "https://example.org/from-dialog"}}, headers: turbo_stream

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(%(action="replace" target="row_url_#{url.id}"))
        expect(response.body).to include("https://example.org/from-dialog", "url-row--changed")
        expect(response.body).not_to include("link_edit")
        expect(url.reload.to).to eq("https://example.org/from-dialog")
        expect(url.last_edited_by).to eq(user)
      end

      it "shows the errors in the dialog and keeps the destination" do
        patch url_path(url), params: {url: {to: "https://"}}, headers: turbo_stream

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include(%(action="update" target="edit_dialog_url_#{url.id}"))
        expect(response.body).to include("must be a valid url", %(value="https://"))
        expect(url.reload.to).to eq("https://example.org/original")
      end

      it "doesn't open for people who can't edit the link" do
        sign_in(create(:user))

        expect do
          get edit_url_path(url), headers: turbo_stream
        end.to raise_error(CanCan::AccessDenied)
      end
    end

    it "rejects an update without url params instead of failing" do
      patch url_path(url), params: {to: "https://example.org/updated"}

      expect(response).to have_http_status(:bad_request)
      expect(url.reload.to).to eq("https://example.org/original")
    end

    it "renders the edit form and preserves the URL when the update is invalid" do
      patch url_path(url), params: {url: {to: "https://ex ample.org"}}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("URL Details")
      expect(url.reload.to).to eq("https://example.org/original")
    end
  end

  describe "shared editing" do
    let(:url) { create(:url, user: user) }
    let(:collaborator) { create(:user) }

    it "lets an owner share edit access by email" do
      expect do
        post url_collaborators_path(url), params: {email: collaborator.email.upcase}
      end.to have_enqueued_mail(UrlCollaboratorMailer, :grant_notification)

      expect(response).to redirect_to(urls_path)
      expect(url.collaborators).to include(collaborator)
      expect(flash[:notice]).to include("can now edit")
    end

    it "does not email a user who already has edit access" do
      UrlCollaborator.create!(url: url, user: collaborator, granted_by: user)

      expect do
        post url_collaborators_path(url), params: {email: collaborator.email}
      end.not_to have_enqueued_mail(UrlCollaboratorMailer, :grant_notification)
    end

    it "approves a pending request when the owner shares directly by email" do
      access_request = UrlAccessRequest.create!(url: url, user: collaborator)

      post url_collaborators_path(url), params: {email: collaborator.email}

      expect(response).to redirect_to(urls_path)
      expect(url.reload.collaborators).to include(collaborator)
      expect(access_request.reload).to be_approved
      expect(access_request.resolved_by).to eq(user)
      expect(access_request.resolved_at).to be_present
    end

    it "renders sharing errors inside the affected link's modal" do
      post url_collaborators_path(url), params: {email: "missing@example.org"}
      follow_redirect!

      error_message = "No user was found with that email address."
      expect(response.body).to include(%(data-url-details-auto-open-value="true"))
      expect(response.body).to include(
        %(<div class="link_details__message link_details__message--error" role="alert">#{error_message}</div>)
      )
      expect(response.body.scan(error_message).length).to eq(1)
    end

    it "updates only the modal error region for Turbo requests" do
      post url_collaborators_path(url),
        params: {email: "missing@example.org"},
        headers: {"Accept" => "text/vnd.turbo-stream.html"}

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include(%(action="replace" target="sharing_feedback_url_#{url.id}"))
      expect(response.body).to include(%(data-url-details-target="feedback"))
      expect(response.body).to include("No user was found with that email address.")
    end

    it "keeps the modal open and updates it after sharing with a Turbo request" do
      post url_collaborators_path(url),
        params: {email: collaborator.email},
        headers: {"Accept" => "text/vnd.turbo-stream.html"}

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include(%(action="replace" target="sharing_feedback_url_#{url.id}"))
      expect(response.body).to include(%(action="replace" target="people_with_access_url_#{url.id}"))
      expect(response.body).to include("#{collaborator.email} can now edit this link.")
      expect(response.body).to include(%(role="status"))
      expect(url.reload.collaborators).to include(collaborator)
    end

    it "lets a collaborator change the destination while preserving the shortcode" do
      UrlCollaborator.create!(url: url, user: collaborator, granted_by: user)
      original_shortcode = url.shortened
      sign_in(collaborator)

      patch url_path(url), params: {url: {to: "https://example.org/shared-edit", shortened: "different-code"}}

      expect(response).to redirect_to(urls_path)
      expect(url.reload.to).to eq("https://example.org/shared-edit")
      expect(url.shortened).to eq(original_shortcode)
      expect(url.last_edited_by).to eq(collaborator)
    end

    it "does not let a collaborator delete the link" do
      UrlCollaborator.create!(url: url, user: collaborator, granted_by: user)
      sign_in(collaborator)

      expect do
        delete url_path(url)
      end.to raise_error(CanCan::AccessDenied)
    end

    it "lets an owner revoke a collaborator's ability to edit" do
      collaboration = UrlCollaborator.create!(url: url, user: collaborator, granted_by: user)
      original_destination = url.to

      expect do
        delete url_collaborator_path(url, collaboration)
      end.to have_enqueued_mail(UrlCollaboratorMailer, :removal_notification)

      expect(response).to redirect_to(urls_path)
      expect(url.reload.collaborators).not_to include(collaborator)

      sign_in(collaborator)
      expect do
        patch url_path(url), params: {url: {to: "https://example.org/revoked-edit"}}
      end.to raise_error(CanCan::AccessDenied)
      expect(url.reload.to).to eq(original_destination)
    end

    it "keeps the modal open and updates it after removing access with a Turbo request" do
      collaboration = UrlCollaborator.create!(url: url, user: collaborator, granted_by: user)

      delete url_collaborator_path(url, collaboration),
        headers: {"Accept" => "text/vnd.turbo-stream.html"}

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include(%(action="replace" target="sharing_feedback_url_#{url.id}"))
      expect(response.body).to include(%(action="replace" target="people_with_access_url_#{url.id}"))
      expect(response.body).to include("Edit access was removed from #{collaborator.email}.")
      expect(response.body).to include(%(role="status"))
      expect(url.reload.collaborators).not_to include(collaborator)
    end

    it "does not let another user grant edit access" do
      sign_in(collaborator)

      expect do
        post url_collaborators_path(url), params: {email: create(:user).email}
      end.to raise_error(CanCan::AccessDenied)
    end
  end

  describe "access requests" do
    let(:url) { create(:url, user: user) }
    let(:requester) { create(:user) }

    it "allows another user to request edit access" do
      sign_in(requester)

      expect do
        post url_access_requests_path(url)
      end.to change(UrlAccessRequest, :count).by(1)
        .and have_enqueued_mail(UrlAccessRequestMailer, :owner_notification)

      expect(response).to redirect_to(urls_path)
      expect(UrlAccessRequest.last).to be_pending
    end

    it "does not email the owner again when the request is already pending" do
      UrlAccessRequest.create!(url: url, user: requester)
      sign_in(requester)

      expect do
        post url_access_requests_path(url)
      end.not_to have_enqueued_mail(UrlAccessRequestMailer, :owner_notification)
    end

    it "reopens a denied request and notifies the owner again" do
      access_request = UrlAccessRequest.create!(
        url: url, user: requester, status: :denied, resolved_by: user, resolved_at: 2.days.ago
      )
      sign_in(requester)

      expect do
        post url_access_requests_path(url)
      end.to have_enqueued_mail(UrlAccessRequestMailer, :owner_notification)

      expect(response).to redirect_to(urls_path)
      expect(access_request.reload).to be_pending
      expect(access_request).to have_attributes(resolved_by: nil, resolved_at: nil)
    end

    it "does not let a recently denied user ask again and email the owner" do
      access_request = UrlAccessRequest.create!(
        url: url, user: requester, status: :denied, resolved_by: user, resolved_at: 1.hour.ago
      )
      sign_in(requester)

      expect do
        post url_access_requests_path(url)
      end.not_to have_enqueued_mail(UrlAccessRequestMailer, :owner_notification)

      expect(flash[:modal_error]["message"]).to include("Your last request was denied. You can ask again in")
      expect(access_request.reload).to be_denied
    end

    it "keeps the modal open and updates it after requesting access with Turbo" do
      sign_in(requester)

      post url_access_requests_path(url), headers: {"Accept" => "text/vnd.turbo-stream.html"}

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include(%(action="replace" target="sharing_feedback_url_#{url.id}"))
      expect(response.body).to include(%(action="replace" target="access_request_footer_url_#{url.id}"))
      expect(response.body).to include("Your edit access request was sent to the link owner.")
      expect(response.body).to include("Edit access requested")
    end

    it "allows the owner to approve a request" do
      access_request = UrlAccessRequest.create!(url: url, user: requester)

      expect do
        patch url_access_request_path(url, access_request), params: {decision: "approve"}
      end.to have_enqueued_mail(UrlAccessRequestMailer, :approval_notification)

      expect(response).to redirect_to(urls_path)
      expect(access_request.reload).to be_approved
      expect(url.reload.collaborators).to include(requester)
    end

    it "allows the owner to deny a request" do
      access_request = UrlAccessRequest.create!(url: url, user: requester)

      expect do
        patch url_access_request_path(url, access_request), params: {decision: "deny"}
      end.to have_enqueued_mail(UrlAccessRequestMailer, :denial_notification)

      expect(response).to redirect_to(urls_path)
      expect(access_request.reload).to be_denied
      expect(url.reload.collaborators).not_to include(requester)
    end

    it "prevents the requester from approving their own request" do
      access_request = UrlAccessRequest.create!(url: url, user: requester)
      sign_in(requester)

      expect do
        patch url_access_request_path(url, access_request), params: {decision: "approve"}
      end.to raise_error(CanCan::AccessDenied)

      expect(access_request.reload).to be_pending
      expect(url.reload.collaborators).not_to include(requester)
    end

    it "rejects a second decision on an already resolved request" do
      access_request = UrlAccessRequest.create!(
        url: url, user: requester, status: :denied, resolved_by: user, resolved_at: 1.day.ago
      )

      expect do
        patch url_access_request_path(url, access_request),
          params: {decision: "approve"},
          headers: {"Accept" => "text/vnd.turbo-stream.html"}
      end.not_to have_enqueued_mail(UrlAccessRequestMailer, :approval_notification)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("This request has already been resolved.")
      expect(access_request.reload).to be_denied
      expect(url.reload.collaborators).not_to include(requester)
    end

    it "keeps the modal open and updates it after approving with Turbo" do
      access_request = UrlAccessRequest.create!(url: url, user: requester)

      patch url_access_request_path(url, access_request),
        params: {decision: "approve"},
        headers: {"Accept" => "text/vnd.turbo-stream.html"}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(action="replace" target="sharing_feedback_url_#{url.id}"))
      expect(response.body).to include(%(action="replace" target="access_requests_url_#{url.id}"))
      expect(response.body).to include(%(action="replace" target="people_with_access_url_#{url.id}"))
      expect(response.body).to include("#{requester.email} can now edit this link.")
    end

    it "keeps the modal open and updates it after denying with Turbo" do
      access_request = UrlAccessRequest.create!(url: url, user: requester)

      patch url_access_request_path(url, access_request),
        params: {decision: "deny"},
        headers: {"Accept" => "text/vnd.turbo-stream.html"}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(action="replace" target="sharing_feedback_url_#{url.id}"))
      expect(response.body).to include(%(action="replace" target="access_requests_url_#{url.id}"))
      expect(response.body).to include("The edit access request was denied.")
      expect(response.body).not_to include(%(target="people_with_access_url_#{url.id}"))
    end
  end

  describe "GET /urls" do
    it "renders only sharing in the sharing dialog, the rest is in the row's menu" do
      collaborator = create(:user)
      url = create(:url, user: user, last_edited_by: collaborator, last_edited_at: 5.minutes.ago)
      UrlCollaborator.create!(url: url, user: collaborator, granted_by: user)

      get urls_path

      expect(response.body).to include(%(Share edit access to "#{url.shortened}"))
      expect(response.body).to include(user.email)
      expect(response.body).to include(collaborator.email)
      expect(response.body).not_to include(collaborator.username)
      expect(response.body).to include(%(data-url-details-details-url-value="#{details_url_path(url)}"))
      expect(response.body).not_to include("Last edit", "Transfer ownership of", "Make owner", "Click statistics")
      expect(response.body).to include(
        %(href="#{stats_url_path(url)}"),
        %(href="#{history_url_path(url)}"),
        %(href="#{edit_url_ownership_path(url)}")
      )
    end

    it "shows a collaborator statistics and history in the row's menu, not ownership transfer" do
      url = create(:url, user: create(:user))
      UrlCollaborator.create!(url: url, user: user, granted_by: url.user)

      get urls_path

      expect(response.body).to include(%(Edit access to "#{url.shortened}"))
      expect(response.body).to include(%(href="#{stats_url_path(url)}"), %(href="#{history_url_path(url)}"))
      expect(response.body).not_to include(%(href="#{edit_url_ownership_path(url)}"))
    end

    it "shows someone who can't edit the link only its statistics in the row's menu" do
      url = create(:url, user: create(:user))

      get urls_path

      expect(response.body).to include(%(href="#{stats_url_path(url)}"))
      expect(response.body).not_to include(%(href="#{history_url_path(url)}"))
    end

    it "ignores a url param that is not a hash" do
      get urls_path, params: {url: "foo"}

      expect(response).to have_http_status(:ok)
    end

    it "pre-fills the destination passed by the bookmarklet" do
      get bookmarklet_urls_path, params: {url: {to: "https://example.org/page"}}

      expect(response.body).to include(%(value="https://example.org/page"))
    end

    it "caps the page size" do
      create_list(:url, 3, user: user)
      stub_const("UrlsController::PER_PAGE_LIMIT", 2)

      get urls_path, params: {per_page: 1_000_000}

      expect(response.body.scan(%(class="link_details_button")).size).to eq(2)
    end

    it "shows the sign out link with its icon" do
      get urls_path

      link = response.body[%r{<a [^>]*class="header-items-item-sign-out".*?</a>}m]
      expect(link).to include('data-turbo-method="delete"', "sign_out", "Sign out")
    end

    it "keeps the other list's page in page links and jumps back to the list" do
      create_list(:url, 2, user: user)
      create_list(:url, 2, user: create(:user))

      get urls_path(per_page: 1, others_page: 2)

      my_page_links = response.body.scan(%r{href="(/urls\?[^"]*#my_urls)"}).flatten
        .map { |href| CGI.unescapeHTML(href) }
      expect(my_page_links).to include(a_string_matching(/my_page=2/).and(a_string_matching(/others_page=2/)))
    end

    it "keeps the search in the sort links" do
      create(:url, user: user, shortened: "findme")

      get search_urls_path, params: {search: "findme"}

      expect(response.body).to include("search=findme&amp;sort=clicks")
    end

    it "shows people with access in the sharing dialog" do
      create(:url, user: user)

      get urls_path

      expect(response.body).to include("People with access")
    end

    it "omits people with access for an unowned link without collaborators" do
      sign_in(create(:user, :superadmin))
      create(:url, user: nil)

      get urls_path

      expect(response.body).not_to include("People with access")
      expect(response.body).not_to include(">Owner<")
    end
  end

  describe "GET /urls/:id/details" do
    it "renders the latest sharing dialog content" do
      url = create(:url, user: user)
      collaborator = create(:user)
      UrlCollaborator.create!(url: url, user: collaborator, granted_by: user)

      get details_url_path(url)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/html")
      expect(response.body).to include(%(<dialog))
      expect(response.body).to include(collaborator.email)
      expect(response.body).to include("People with access")
      expect(response.body).not_to include("Make owner", "Click statistics")
    end
  end

  describe "dialogs from the row's menu" do
    let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }
    let(:url) { create(:url, user: user, to: "https://example.org/v1") }

    it "loads click statistics as a dialog into the link's row, and as a page without JavaScript" do
      UrlReferrerClick.create!(url: url, referrer_domain: "linkedin.com", clicks: 7)

      get stats_url_path(url), headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include(%(action="update" target="menu_dialog_url_#{url.id}"))
      expect(response.body).to include("<dialog", %(Click statistics for "#{url.shortened}"), "linkedin.com")

      get stats_url_path(url)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(Click statistics for "#{url.shortened}"), "linkedin.com", "Back to links")
      expect(response.body).not_to include("<dialog")
    end

    it "shows statistics to anyone signed in" do
      sign_in(create(:user))

      get stats_url_path(url), headers: turbo_stream

      expect(response).to have_http_status(:ok)
    end

    it "loads the last edit and destination history, with a message box for restores" do
      url.update_with_editor({to: "https://example.org/v2"}, editor: user)

      get history_url_path(url), headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(action="update" target="menu_dialog_url_#{url.id}"))
      expect(response.body).to include(%(History of "#{url.shortened}"), "Last edit", "Destination history")
      expect(response.body).to include("https://example.org/v1", "Restore previous")
      expect(response.body).to include(%(id="history_feedback_url_#{url.id}"), %(id="revisions_url_#{url.id}"))

      get history_url_path(url)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Destination history", "Restore previous")
    end

    it "says so when the destination was never changed" do
      get history_url_path(url), headers: turbo_stream

      expect(response.body).to include("hasn't been changed since the link was created")
      expect(response.body).not_to include("Last edit")
    end

    it "doesn't show history to people who can't edit the link" do
      sign_in(create(:user))

      expect do
        get history_url_path(url), headers: turbo_stream
      end.to raise_error(CanCan::AccessDenied)
    end

    it "loads ownership transfer with the editors who can be made owners" do
      editor = create(:user)
      UrlCollaborator.create!(url: url, user: editor, granted_by: user)

      get edit_url_ownership_path(url), headers: turbo_stream

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(action="update" target="menu_dialog_url_#{url.id}"))
      expect(response.body).to include(%(Transfer ownership of "#{url.shortened}"), "Current owner", user.email)
      expect(response.body).to include("Make owner", editor.email, "Keep current owner as editor")
      expect(response.body).to include(%(id="ownership_feedback_url_#{url.id}"))

      get edit_url_ownership_path(url)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(%(Transfer ownership of "#{url.shortened}"), "Make owner")
    end

    it "doesn't let an editor open ownership transfer" do
      someone_elses = create(:url, user: create(:user))
      UrlCollaborator.create!(url: someone_elses, user: user, granted_by: someone_elses.user)

      expect do
        get edit_url_ownership_path(someone_elses), headers: turbo_stream
      end.to raise_error(CanCan::AccessDenied)
    end
  end

  describe "GET /urls/:id/qr" do
    it "returns an inline PNG QR code for the short URL" do
      url = create(:url, user: user, shortened: "qr-code")

      get qr_url_path(url)

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/png")
      expect(response.headers["Content-Disposition"]).to include("inline")
      expect(response.body.bytes.first(8)).to eq([137, 80, 78, 71, 13, 10, 26, 10])
    end
  end
end
# rubocop:enable Metrics/BlockLength
