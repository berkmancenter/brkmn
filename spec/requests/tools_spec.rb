# frozen_string_literal: true

require "rails_helper"

# Tools in the header: pages with tabs like Settings, bulk import is the only tool for now.
RSpec.describe "Tools", type: :request do
  let(:user) { create(:user, confirmed_at: Time.current) }

  before { sign_in(user) }

  it "links Tools in the header to bulk import" do
    get urls_path

    tools = response.parsed_body.at_css(".header-items a.header-items-item-tools")
    expect(tools.text.squish).to eq("Tools")
    expect(tools["href"]).to eq(bulk_urls_path)
    # Bulk import is only in Tools, not next to the form anymore
    expect(response.body).not_to include("add-form__bulk-link")
  end

  it "shows bulk import as the current tab of Tools" do
    get bulk_urls_path

    current_tab = response.parsed_body.at_css("nav[aria-label='Tools'] li.is-active a[aria-current='page']")
    expect(current_tab.text).to eq("Bulk import")
    expect(current_tab["href"]).to eq(bulk_urls_path)
  end
end
