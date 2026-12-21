# frozen_string_literal: true

require "rails_helper"

# The header's menu needs the signed-in user, also on pages whose controller
# doesn't look the user up before it draws the page.
RSpec.describe "Page header", type: :request do
  let(:user) { create(:user, confirmed_at: Time.current) }
  let(:url) { create(:url, user: user, shortened: "header-demo") }

  it "shows the menu on the bulk import page" do
    sign_in(user)

    get bulk_urls_path

    expect(response.body).to include('class="header-items"', user.email)
  end

  it "shows the menu on a link's preview page when signed in" do
    sign_in(user)

    get preview_shortened_path(url.shortened)

    expect(response.body).to include('class="header-items"', user.email)
  end

  it "shows only the site name on a link's preview page for visitors" do
    get preview_shortened_path(url.shortened)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('class="brand-name"')
    expect(response.body).not_to include('class="header-items"')
  end
end
