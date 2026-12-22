# frozen_string_literal: true

require "rails_helper"

# The short code, title, note and tags are folded away in the form that creates a link
RSpec.describe "Optional fields of the create form", type: :system do
  let(:user) { create(:user) }
  let(:details) { "details.add-form__details" }

  before do
    sign_in(user)
    visit urls_path
    # Before the controller is there, a click opens it at once like any <details>
    Timeout.timeout(Capybara.default_max_wait_time) { sleep 0.05 until accordion_connected? }
    # Slow, so the specs see it move
    page.execute_script("document.querySelector(arguments[0]).dataset.accordionDurationValue = '1500'", details)
  end

  def accordion_connected?
    page.evaluate_script("!!window.Stimulus?.controllers.some((controller) => controller.identifier === 'accordion')")
  end

  def animations
    page.evaluate_script("document.querySelector(arguments[0]).getAnimations().length", details)
  end

  it "slides them open and closed" do
    expect(page).to have_no_field("Short code")

    find("summary", text: "Optional short code, title, note & tags").click
    expect(animations).to eq(1)
    expect(page).to have_css("#{details}[open][style*='overflow']")

    # Done: nothing is cut off anymore
    expect(page).to have_no_css("#{details}[style*='overflow']")
    expect(page).to have_field("Short code")
    expect(animations).to eq(0)

    find("summary", text: "Optional short code, title, note & tags").click
    # Still open while it closes, the arrow turns back already
    expect(page).to have_css("#{details}[open].add-form__details--closing")

    expect(page).to have_no_css("#{details}[open]")
    expect(page).to have_no_css("#{details}.add-form__details--closing")
    expect(page).to have_no_field("Short code")
  end

  it "turns back when clicked while it moves" do
    summary = find("summary", text: "Optional short code, title, note & tags")
    summary.click
    summary.click

    expect(page).to have_css("#{details}.add-form__details--closing")
    expect(page).to have_no_css("#{details}[open]")
    expect(animations).to eq(0)
    expect(page).to have_no_field("Short code")
  end
end
