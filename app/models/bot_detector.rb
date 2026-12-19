# frozen_string_literal: true

# Identifies search crawlers, monitoring probes, and social/chat link-preview
# unfurlers so their requests don't inflate human click counts.
module BotDetector
  BOT_PATTERN = Regexp.union(
    /slackbot/i,
    /twitterbot/i,
    /facebookexternalhit/i,
    /facebot/i,
    /linkedinbot/i,
    /discordbot/i,
    /whatsapp/i,
    /telegrambot/i,
    /applebot/i,
    /googlebot/i,
    /bingbot/i,
    /duckduckbot/i,
    /baiduspider/i,
    /yandexbot/i,
    /semrushbot/i,
    /ahrefsbot/i,
    /mj12bot/i,
    /bytespider/i,
    /gptbot/i,
    /claudebot/i,
    /perplexitybot/i,
    /meta-externalagent/i,
    # Only the crawler, "[Pinterest/iOS]" is the app's in-app browser.
    /pinterestbot/i,
    %r{pinterest/0\.}i,
    /embedly/i,
    /quora link preview/i,
    /vkshare/i,
    /skypeuripreview/i,
    /mattermost/i,
    /mastodon/i,
    /pleroma/i,
    /misskey/i,
    /pingdom/i,
    /statuscake/i,
    /uptimerobot/i,
    /lighthouse/i,
    /\bbot\b/i,
    /crawler/i,
    /spider/i,
    /slurp/i,
    /link[ _-]?preview/i,
    /unfurl/i
  ).freeze

  def self.bot?(request)
    return true if request.head?

    user_agent = request.user_agent.to_s
    return false if user_agent.blank?

    BOT_PATTERN.match?(user_agent)
  end
end
