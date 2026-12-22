# frozen_string_literal: true

require "rails_helper"

# Help in the header opens the user manual (docs/user-manual.md) in the app.
RSpec.describe "User manual", type: :request do
  let(:user) { create(:user, confirmed_at: Time.current) }

  context "when signed in" do
    before { sign_in(user) }

    it "links Help in the header to the user manual" do
      get urls_path

      help = response.parsed_body.at_css(".header-items a.header-items-item-help")
      expect(help.text.squish).to eq("Help")
      expect(help["href"]).to eq(user_manual_path)
      expect(help["target"]).to be_nil
    end

    it "shows the user manual with its contents and pictures" do
      get user_manual_path

      expect(response).to have_http_status(:ok)
      page = response.parsed_body
      expect(page.at_css("title").text).to start_with("brkmn User Manual")
      expect(page.at_css(".user-manual h4").text).to eq("brkmn User Manual")
      expect(page.at_css(".user-manual__text h2#7-bulk-csv-import").text).to eq("7. Bulk CSV import")
      expect(page.at_css(".user-manual__text a[href='#7-bulk-csv-import']")).to be_present
      expect(page.at_css(".user-manual__text img[src='/help/images/07-bulk-import.png']")).to be_present
    end

    it "serves the pictures of the manual" do
      get user_manual_image_path("07-bulk-import.png")

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/png")
      expect(response.body.b).to eq(Rails.root.join("docs/images/07-bulk-import.png").binread)
    end

    it "serves no other files" do
      get user_manual_image_path("missing.png")
      expect(response).to have_http_status(:not_found)

      ["../user-manual.md", "..%2Fuser-manual.md", "../../config/database.yml"].each do |path|
        get "/help/images/#{path}"

        expect(response).not_to be_successful, "#{path} should not be served"
        expect(response.body).not_to include("brkmn User Manual")
      end
    end
  end

  context "when signed out" do
    it "asks to sign in for the manual" do
      get user_manual_path

      expect(response).to redirect_to(new_user_session_path)
    end

    # Devise redirects only pages, a picture is not one
    it "serves no pictures" do
      get user_manual_image_path("07-bulk-import.png")

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
