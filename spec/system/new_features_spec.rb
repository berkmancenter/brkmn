# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe "Extended application features", type: :system do
  let(:owner) { create(:user, confirmed_at: Time.current) }
  let(:colleague) { create(:user, confirmed_at: Time.current) }
  let(:admin) { create(:user, :superadmin, confirmed_at: Time.current) }

  it "checks shortcode availability live, keeps input on validation error, and saves metadata and tags" do
    create(:url, user: owner, shortened: "taken-code")
    sign_in(owner)
    visit urls_path

    fill_in "url_shortened", with: "taken-code"
    expect(page).to have_css(".shortcode-check__status--unavailable", text: "already in use")

    fill_in "URL to shorten", with: "https://ex ample.org"
    click_button "Shorten"
    expect(page).to have_text("must be a valid url")
    expect(page).to have_field("URL to shorten", with: "https://ex ample.org")
    expect(page).to have_field("url_shortened", with: "taken-code")

    fill_in "URL to shorten", with: "https://example.org/new-doc"
    fill_in "url_shortened", with: "fresh-doc"
    expect(page).to have_css(".shortcode-check__status--available", text: "Available")

    find("summary", text: "Optional title, note & tags").click
    fill_in "Title", with: "Fresh Document"
    fill_in "Tags", with: "research, docs"
    fill_in "Note", with: "Important lab document"
    click_button "Shorten"

    within "#my_urls" do
      expect(page).to have_link("fresh-doc")
      expect(page).to have_text("Fresh Document")
      expect(page).to have_text("Important lab document")
      expect(page).to have_link("research")
    end
  end

  it "shows click analytics, revision history with revert, and ownership transfer in the details dialog" do
    url = create(:url, user: owner, shortened: "history-demo", to: "https://example.org/v1", clicks: 12, bot_clicks: 3, last_clicked_at: 2.hours.ago)
    UrlDailyClick.create!(url: url, clicked_on: Time.current.utc.to_date, clicks: 5, bot_clicks: 1)
    UrlReferrerClick.create!(url: url, referrer_domain: "linkedin.com", clicks: 7)
    url.update_with_editor({to: "https://example.org/v2"}, editor: owner)

    sign_in(owner)
    visit urls_path

    click_button "View sharing and link details for history-demo"
    within "dialog[open]" do
      expect(page).to have_text("Click statistics")
      expect(page).to have_text("linkedin.com")
      expect(page).to have_text("Destination history")
      expect(page).to have_text("https://example.org/v1")

      accept_confirm("Restore destination to https://example.org/v1?") do
        click_button "Restore previous"
      end
      expect(page).to have_css("[role='status']", text: "Destination restored to https://example.org/v1.")

      fill_in "New owner email", with: colleague.email
      accept_confirm("Transfer ownership of “history-demo” to this user?") do
        click_button "Transfer"
      end
    end

    expect(page).to have_text("#{colleague.email} is now the owner of this link.")
    expect(url.reload.user).to eq(colleague)
  end

  it "supports list filters, bulk import, and public link previews" do
    create(:url, user: owner, shortened: "tagged-item", to: "https://example.org/tagged", title: "Tagged Item", tag_list: "events", clicks: 5)
    create(:url, user: owner, shortened: nil, to: "https://example.org/unused", clicks: 0)

    sign_in(owner)
    visit urls_path

    select "events", from: "Tag"
    click_button "Apply filters"
    expect(page).to have_link("tagged-item")
    expect(page).to have_no_link("https://example.org/unused")

    click_link "Bulk import"
    fill_in "Or paste URLs / CSV lines", with: "to,shortened,title\nhttps://example.org/b1,bulk-sys-1,Bulk One\n"
    click_button "Import URLs"
    expect(page).to have_text("Imported 1 link")
    expect(page).to have_link(href: %r{/bulk-sys-1\z})

    visit "/tagged-item+"
    expect(page).to have_text("Link preview")
    expect(page).to have_text("example.org")
    expect(page).to have_text("Tagged Item")
    expect(page).to have_link("Continue to destination", href: "https://example.org/tagged")
  end
end
# rubocop:enable Metrics/BlockLength
