# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "Admin Users", type: :request do
  let(:superadmin) { create(:user, :superadmin, confirmed_at: Time.current) }
  let(:regular_user) { create(:user, confirmed_at: Time.current) }

  describe "access control" do
    it "redirects non-superadmins away from user management" do
      sign_in(regular_user)
      get admin_users_path

      expect(response).to redirect_to(urls_path)
    end
  end

  describe "when signed in as a superadmin" do
    before { sign_in(superadmin) }

    it "lists users, supports filters, and displays orphaned links" do
      locked_user = create(:user, confirmed_at: Time.current, locked_at: 10.minutes.ago)
      external_user = create(:user, api_only: true)
      orphan = create(:url, user: nil, shortened: "orphan-link")

      get admin_users_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(superadmin.email, locked_user.email, external_user.email, orphan.shortened)

      get admin_users_path(role: "external")
      expect(response.body).to include(external_user.email)
      expect(response.body).not_to include(locked_user.email)

      get admin_users_path(status: "locked")
      expect(response.body).to include(locked_user.email)
      expect(response.body).not_to include(external_user.email)
    end

    it "unlocks a locked account" do
      locked_user = create(:user, confirmed_at: Time.current, locked_at: 10.minutes.ago, failed_attempts: 10)

      patch unlock_admin_user_path(locked_user)

      expect(response).to redirect_to(admin_users_path)
      expect(locked_user.reload).not_to be_locked
    end

    it "toggles superadmin privileges with safety guards" do
      patch toggle_superadmin_admin_user_path(regular_user)
      expect(regular_user.reload).to be_superadmin

      patch toggle_superadmin_admin_user_path(regular_user)
      expect(regular_user.reload).not_to be_superadmin

      # Cannot remove own superadmin role
      patch toggle_superadmin_admin_user_path(superadmin)
      expect(superadmin.reload).to be_superadmin
      expect(flash[:alert]).to include("cannot change your own")

      # Cannot grant superadmin to API-only account
      external_user = create(:user, api_only: true)
      patch toggle_superadmin_admin_user_path(external_user)
      expect(external_user.reload).not_to be_superadmin
      expect(flash[:alert]).to include("API-only")
    end

    it "refuses to unlock an account that isn't locked" do
      patch unlock_admin_user_path(regular_user)

      expect(flash[:alert]).to include("is not locked")
    end

    it "refuses to reassign links to an unknown email or to the same user" do
      departing = create(:user, confirmed_at: Time.current)
      link = create(:url, user: departing)
      orphan = create(:url, user: nil)

      post reassign_urls_admin_user_path(departing), params: {target_email: "nobody@example.org"}
      expect(flash[:alert]).to include("No user was found")

      post reassign_urls_admin_user_path(departing), params: {target_email: departing.email.upcase}
      expect(flash[:alert]).to include("Choose a different user")

      post reassign_orphaned_urls_admin_users_path, params: {target_email: ""}
      expect(flash[:alert]).to include("No user was found")

      expect(link.reload.user).to eq(departing)
      expect(orphan.reload.user).to be_nil
    end

    it "bulk-reassigns all links of a user and orphaned links" do
      departing = create(:user, confirmed_at: Time.current)
      new_owner = create(:user, confirmed_at: Time.current)
      link1 = create(:url, user: departing)
      link2 = create(:url, user: departing)
      UrlCollaborator.create!(url: link1, user: new_owner, granted_by: departing)
      access_request = UrlAccessRequest.create!(url: link2, user: new_owner)

      post reassign_urls_admin_user_path(departing), params: {target_email: new_owner.email}

      expect(link1.reload.user).to eq(new_owner)
      expect(link2.reload.user).to eq(new_owner)
      expect(link1.collaborators).not_to include(new_owner)
      expect(access_request.reload).to be_approved

      orphan1 = create(:url, user: nil)
      orphan2 = create(:url, user: nil)

      post reassign_orphaned_urls_admin_users_path, params: {target_email: new_owner.email, url_ids: [orphan1.id]}
      expect(orphan1.reload.user).to eq(new_owner)
      expect(orphan2.reload.user).to be_nil

      post reassign_orphaned_urls_admin_users_path, params: {target_email: new_owner.email}
      expect(orphan2.reload.user).to eq(new_owner)
    end
  end
end
# rubocop:enable Metrics/BlockLength
