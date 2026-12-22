# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Following a short link", type: :system do
  let(:destination) { "#{page.server.base_url}#{new_user_session_path}" }
  let(:url) { create(:url, to: destination, title: "Log-in page") }

  it "shows where the link leads, counts down and then opens the destination" do
    AppSetting.current.update!(redirect_countdown_seconds: 2)

    visit shortened_path(url.shortened)

    expect(page).to have_text("You are being redirected")
    expect(page).to have_css(".link-redirect__lead", text: "Taking you to 127.0.0.1 in")
    expect(page).to have_text("Log-in page")
    expect(page).to have_css(".link-redirect__lead", text: "in 1 second.")

    expect(page).to have_current_path(new_user_session_path)
    expect(page).to have_button("Log in")
    expect(url.reload.clicks).to eq(1)
  end

  it "goes right away with Go now" do
    AppSetting.current.update!(redirect_countdown_seconds: 10)

    visit shortened_path(url.shortened)
    expect(page).to have_css(".link-redirect__lead", text: "in 10 seconds.")

    click_link "Go now"

    expect(page).to have_current_path(new_user_session_path)
    expect(page).to have_button("Log in")
  end

  it "shows a not-found page for an unknown short link" do
    visit shortened_path("unknown-browser-link")

    expect(page).to have_text("Not found")
    expect(page).to have_text("we couldn't find that shortened URL")
  end
end
