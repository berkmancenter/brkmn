# frozen_string_literal: true

require "rails_helper"

module ListHeadingText
  # The heading's text with its count, of the last response
  def heading_text(selector)
    response.parsed_body.at_css(selector).text.squish
  end
end

RSpec.describe "Counts next to the link list headings", type: :request do
  include ListHeadingText

  let(:user) { create(:user, confirmed_at: Time.current) }

  before { sign_in(user) }

  it "counts every page of both lists, also the orphaned links" do
    create_list(:url, 3, user: user)
    create_list(:url, 2)
    create(:url, :without_user)

    get urls_path(per_page: 1)
    expect([heading_text("#my_urls h4"), heading_text("#not_my_urls h4")]).to eq(["My URLs 3", "All URLs 3"])

    get urls_path(ownership: "orphaned")
    expect(heading_text("#not_my_urls h4")).to eq("Orphaned URLs (no owner) 1")
  end

  it "updates the count of my links when a new one is added without reloading" do
    create_list(:url, 2, user: user)

    post urls_path,
      params: {url: {to: "https://example.org/new"}},
      headers: {"Accept" => "text/vnd.turbo-stream.html"}

    expect(response.body).to include(
      '<turbo-stream action="replace" target="my_urls_count"><template>' \
      '<span id="my_urls_count" class="list-count">3</span></template></turbo-stream>'
    )
  end
end

RSpec.describe "Counts next to the Settings list headings", type: :request do
  include ListHeadingText

  it "counts the user's own API tokens, also the revoked ones" do
    user = create(:user, confirmed_at: Time.current)
    create(:api_token, user: user)
    create(:api_token, :revoked, user: user)
    create(:api_token)
    sign_in(user)

    get api_tokens_path

    expect(heading_text(".api-tokens > h5")).to eq("API tokens 2")
  end

  it "counts users, orphaned links and all API tokens for superadmins" do
    create_list(:url, 2, :without_user)
    create_list(:api_token, 3)
    sign_in(create(:user, :superadmin, confirmed_at: Time.current))

    get admin_users_path
    expect(heading_text(".api-tokens > h5")).to eq("Users #{User.count}")
    expect(heading_text("#orphaned_links h5")).to eq("Orphaned links 2")

    get admin_api_tokens_path
    expect(heading_text(".api-tokens > h5")).to eq("All API tokens 3")
  end
end
