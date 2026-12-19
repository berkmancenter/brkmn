# frozen_string_literal: true

# Records redirect hits atomically without storing visitor IPs or other PII:
# total clicks, daily aggregates, bot/preview counts, and coarse referrer hosts.
module UrlClickRecorder
  def self.record(url, request, settings: AppSetting.current)
    today = Time.current.utc.to_date
    if settings.filter_bot_clicks? && BotDetector.bot?(request)
      record_bot_click(url, today)
    else
      record_human_click(url, today, extract_referrer_domain(request.referer))
    end
  end

  def self.extract_referrer_domain(referer)
    return UrlReferrerClick::DIRECT if referer.blank?

    uri = URI.parse(referer.to_s.strip)
    return UrlReferrerClick::DIRECT unless uri.is_a?(URI::HTTP) && uri.host.present?

    host = uri.host.downcase.delete_prefix("www.")
    host.presence&.first(255) || UrlReferrerClick::DIRECT
  rescue URI::InvalidURIError
    UrlReferrerClick::DIRECT
  end

  def self.record_human_click(url, clicked_on, referrer_domain)
    Url.where(id: url.id).update_all(
      ["clicks = COALESCE(clicks, 0) + 1, last_clicked_at = ?", Time.current]
    )
    upsert_daily_click(url.id, clicked_on, clicks: 1, bot_clicks: 0)
    upsert_referrer_click(url.id, capped_referrer_domain(url.id, referrer_domain))
  end

  # A new host after the limit is counted as "other", so scripts sending
  # random Referer headers can't add rows without end.
  def self.capped_referrer_domain(url_id, referrer_domain)
    return referrer_domain if referrer_domain == UrlReferrerClick::DIRECT

    known = UrlReferrerClick.where(url_id: url_id)
    return referrer_domain if known.exists?(referrer_domain: referrer_domain)
    return referrer_domain if known.count < UrlReferrerClick::MAX_DOMAINS_PER_URL

    UrlReferrerClick::OTHER
  end

  def self.record_bot_click(url, clicked_on)
    Url.update_counters(url.id, bot_clicks: 1)
    upsert_daily_click(url.id, clicked_on, clicks: 0, bot_clicks: 1)
  end

  def self.upsert_daily_click(url_id, clicked_on, clicks:, bot_clicks:)
    sql = ActiveRecord::Base.sanitize_sql_array(
      [
        <<~SQL.squish,
          INSERT INTO url_daily_clicks (url_id, clicked_on, clicks, bot_clicks)
          VALUES (?, ?, ?, ?)
          ON CONFLICT (url_id, clicked_on)
          DO UPDATE SET
            clicks = url_daily_clicks.clicks + EXCLUDED.clicks,
            bot_clicks = url_daily_clicks.bot_clicks + EXCLUDED.bot_clicks
        SQL
        url_id,
        clicked_on,
        clicks,
        bot_clicks
      ]
    )
    ActiveRecord::Base.connection.execute(sql)
  end

  def self.upsert_referrer_click(url_id, referrer_domain)
    sql = ActiveRecord::Base.sanitize_sql_array(
      [
        <<~SQL.squish,
          INSERT INTO url_referrer_clicks (url_id, referrer_domain, clicks)
          VALUES (?, ?, 1)
          ON CONFLICT (url_id, referrer_domain)
          DO UPDATE SET clicks = url_referrer_clicks.clicks + 1
        SQL
        url_id,
        referrer_domain
      ]
    )
    ActiveRecord::Base.connection.execute(sql)
  end

  private_class_method :record_human_click,
    :record_bot_click,
    :capped_referrer_domain,
    :upsert_daily_click,
    :upsert_referrer_click
end
