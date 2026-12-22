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

    expect(page).to have_no_field("url_shortened")
    find("summary", text: "Optional short code, title, note & tags").click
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

    fill_in "Title", with: "Fresh Document"
    fill_in "Tags", with: "research, docs"
    fill_in "Note", with: "Important lab document"
    click_button "Shorten"

    within "#my_urls" do
      expect(page).to have_short_code("fresh-doc")
      expect(page).to have_text("Fresh Document")
      expect(page).to have_text("Important lab document")
      expect(page).to have_link("research")
    end
  end

  it "opens click statistics, history with restore, and ownership transfer from the row's menu" do
    url = create(:url, user: owner, shortened: "history-demo", to: "https://example.org/v1", clicks: 12, bot_clicks: 3, last_clicked_at: 2.hours.ago)
    UrlDailyClick.create!(url: url, clicked_on: Time.current.utc.to_date, clicks: 5, bot_clicks: 1)
    UrlReferrerClick.create!(url: url, referrer_domain: "linkedin.com", clicks: 7)
    url.update_with_editor({to: "https://example.org/v2"}, editor: owner)
    UrlCollaborator.create!(url: url, user: colleague, granted_by: owner)

    sign_in(owner)
    visit urls_path

    click_button "Share edit access to history-demo"
    within "dialog[open]" do
      expect(page).to have_text("People with access")
      expect(page).to have_no_text("Click statistics")
      expect(page).to have_no_text("Destination history")
      expect(page).to have_no_button("Make owner")
      expect(page).to have_no_field("New owner email")
      click_button "Close"
    end

    open_row_menu_item("history-demo", "Statistics")
    within "dialog[open]" do
      expect(page).to have_text('Click statistics for "history-demo"')
      expect(page).to have_text("linkedin.com")
      find(".link_details__footer").click_button "Close"
    end
    expect(page).to have_no_css("dialog[open]")

    open_row_menu_item("history-demo", "History")
    within "dialog[open]" do
      expect(page).to have_text("Destination history")
      expect(page).to have_text("https://example.org/v1")

      accept_confirm("Restore destination to https://example.org/v1?") do
        click_button "Restore previous"
      end
      expect(page).to have_css("[role='status']", text: "Destination restored to https://example.org/v1.")
      find(".link_details__footer").click_button "Close"
    end
    within "#row_url_#{url.id}" do
      expect(page).to have_link("https://example.org/v1")
    end

    open_row_menu_item("history-demo", "Transfer ownership")
    within "dialog[open]" do
      expect(page).to have_button("Make #{colleague.email} the owner")
      fill_in "New owner email", with: colleague.email
      accept_confirm("Transfer ownership of “history-demo” to this user?") do
        click_button "Transfer"
      end
    end

    expect(page).to have_text("#{colleague.email} is now the owner of this link.")
    expect(page).to have_no_css("dialog[open]")
    expect(url.reload.user).to eq(colleague)
  end

  it "lets a superadmin make an editor the owner and keeps the dialog open" do
    url = create(:url, user: owner, shortened: "promote-me")
    UrlCollaborator.create!(url: url, user: colleague, granted_by: owner)

    sign_in(admin)
    visit urls_path

    open_row_menu_item("promote-me", "Transfer ownership")
    within "dialog[open]" do
      accept_confirm("Transfer ownership of “promote-me” to #{colleague.email}?") do
        click_button "Make #{colleague.email} the owner"
      end
      expect(page).to have_css("[role='status']", text: "#{colleague.email} is now the owner of this link.")
      expect(page).to have_button("Make #{owner.email} the owner")
    end
    expect(url.reload.user).to eq(colleague)
  end

  it "supports list filters, bulk import, and public link previews" do
    create(:url, user: owner, shortened: "tagged-item", to: "https://example.org/tagged", title: "Tagged Item", tag_list: "events", clicks: 5)
    create(:url, user: owner, shortened: nil, to: "https://example.org/unused", clicks: 0)

    sign_in(owner)
    visit urls_path

    select "events", from: "Tag"
    click_button "Apply filters"
    expect(page).to have_short_code("tagged-item")
    expect(page).to have_no_link("https://example.org/unused")

    click_link "Tools"
    expect(page).to have_css(".api-tokens__settings-tabs li.is-active", text: "Bulk import")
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

  it "lets a superadmin manage users, unlock accounts, reassign orphans, and configure site settings" do
    locked = create(:user, confirmed_at: Time.current, locked_at: 5.minutes.ago, failed_attempts: 10)
    orphan = create(:url, user: nil, shortened: "legacy-orphan")

    sign_in(admin)
    visit admin_users_path

    within "#user_#{locked.id}" do
      expect(page).to have_text("Locked")
      accept_confirm("Unlock #{locked.email}?") { click_button "Unlock" }
    end
    expect(page).to have_text("Account for #{locked.email} was unlocked.")

    within "#orphaned_links" do
      expect(page).to have_text("legacy-orphan")
      fill_in "Assign orphaned links to", with: owner.email
      accept_confirm { click_button "Assign orphaned links" }
    end
    expect(page).to have_text("Assigned 1 orphaned link to #{owner.email}.")
    expect(orphan.reload.user).to eq(owner)

    click_link "Site settings"
    fill_in "Blocked destination domains", with: "spam.example"
    expect(page).to have_checked_field("Case-insensitive shortcode matching")
    uncheck "Case-insensitive shortcode matching"
    click_button "Save settings"

    expect(page).to have_text("Site settings were saved.")
    expect(AppSetting.current.blocked_domains_list).to eq(["spam.example"])
    expect(AppSetting.current.case_insensitive_shortcodes?).to be(false)
  end

  def open_row_menu_item(shortened, item)
    click_button "More actions for #{shortened}"
    within "[popover]:popover-open" do
      click_link item
    end
    expect(page).to have_css("dialog[open]")
  end
end
# rubocop:enable Metrics/BlockLength
