# frozen_string_literal: true

# The short code in a row of the link lists is text, not a link (opening it
# from the list would count as a click).
module ShortCodeMatchers
  def have_short_code(code)
    have_css(".shortened-title-link", exact_text: code)
  end

  def have_no_short_code(code)
    have_no_css(".shortened-title-link", exact_text: code)
  end

  def find_short_code(code)
    find(".shortened-title-link", exact_text: code)
  end
end

RSpec.configure do |config|
  config.include ShortCodeMatchers, type: :system
end
