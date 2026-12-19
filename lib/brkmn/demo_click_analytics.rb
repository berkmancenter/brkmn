# frozen_string_literal: true

module Brkmn
  # Deterministic daily clicks and referrer breakdowns for demo links.
  class DemoClickAnalytics
    REFERRER_POOL = %w[
      direct
      newsletter.example.org
      linkedin.com
      mastodon.social
      cyber.harvard.edu
      slack.com
    ].freeze

    def initialize(random:)
      @random = random
    end

    def load(links)
      today = Time.current.utc.to_date
      links.each_value do |url|
        next unless url.clicks.to_i.positive?

        daily_rows = build_daily_clicks(url, today)
        UrlDailyClick.insert_all(daily_rows) if daily_rows.any?

        referrer_rows = build_referrer_clicks(url)
        UrlReferrerClick.insert_all(referrer_rows) if referrer_rows.any?
      end
    end

    private

    def build_daily_clicks(url, today)
      base = [url.clicks / 60, 1].max
      30.times.filter_map do |offset|
        date = today - (29 - offset).days
        clicks = (@random.rand * base * (0.4 + (offset / 30.0))).round
        bots = url.bot_clicks.to_i.positive? ? (@random.rand * [base / 8, 2].max).round : 0
        next if clicks.zero? && bots.zero?

        {url_id: url.id, clicked_on: date, clicks: clicks, bot_clicks: bots}
      end
    end

    def build_referrer_clicks(url)
      remaining = [url.clicks, 500].min
      chosen = REFERRER_POOL.first(3 + @random.rand(3))
      chosen.each_with_index.filter_map do |domain, idx|
        share = idx == chosen.length - 1 ? remaining : (remaining * (0.25 + (@random.rand * 0.35))).round
        remaining -= share
        next unless share.positive?

        {url_id: url.id, referrer_domain: domain, clicks: share}
      end
    end
  end
end
