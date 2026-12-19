# frozen_string_literal: true

require "rails_helper"

RSpec.describe BotDetector do
  def fake_request(method: "GET", user_agent: "")
    instance_double(ActionDispatch::Request, head?: method == "HEAD", user_agent: user_agent)
  end

  it "flags HEAD requests as bots" do
    expect(described_class.bot?(fake_request(method: "HEAD"))).to be(true)
  end

  it "flags known crawlers and link-preview unfurlers" do
    [
      "Slackbot-LinkExpanding 1.0 (+https://api.slack.com/robots)",
      "Twitterbot/1.0",
      "facebookexternalhit/1.1",
      "LinkedInBot/1.0",
      "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)",
      "WhatsApp/2.23.20.0 A",
      "Discordbot/2.0",
      "Mozilla/5.0 (compatible; Pinterestbot/1.0; +http://www.pinterest.com/bot.html)",
      "Pinterest/0.2 (+http://www.pinterest.com/bot.html)"
    ].each do |ua|
      expect(described_class.bot?(fake_request(user_agent: ua))).to be(true), "expected #{ua} to be a bot"
    end
  end

  it "treats standard browsers and blank user agents as human" do
    [
      "",
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/128.0.0.0 Safari/537.36",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_5) AppleWebKit/605.1.15 Version/17.5 Safari/605.1.15",
      "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148 [Pinterest/iOS]"
    ].each do |ua|
      expect(described_class.bot?(fake_request(user_agent: ua))).to be(false), "expected #{ua} not to be a bot"
    end
  end
end
