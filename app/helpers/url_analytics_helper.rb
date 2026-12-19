# frozen_string_literal: true

module UrlAnalyticsHelper
  SPARKLINE_WIDTH = 480
  SPARKLINE_HEIGHT = 96
  SPARKLINE_BOTTOM_PADDING = 4

  def click_series_totals(series)
    last_7 = series.last(7).sum { |day| day[:clicks] }
    last_30 = series.sum { |day| day[:clicks] }
    max_clicks = [series.pluck(:clicks).max || 0, 1].max
    {last_7: last_7, last_30: last_30, max: max_clicks}
  end

  def click_sparkline_bars(series)
    return [] if series.empty?

    max_clicks = [series.pluck(:clicks).max || 0, 1].max
    bar_slot = SPARKLINE_WIDTH.to_f / series.size
    bar_width = [bar_slot - 2, 2].max
    usable_height = SPARKLINE_HEIGHT - SPARKLINE_BOTTOM_PADDING - 4

    series.each_with_index.map do |day, index|
      bar_height = day[:clicks].positive? ? [(day[:clicks].to_f / max_clicks) * usable_height, 3].max : 2
      {
        x: (index * bar_slot).round(1),
        y: (SPARKLINE_HEIGHT - SPARKLINE_BOTTOM_PADDING - bar_height).round(1),
        width: bar_width.round(1),
        height: bar_height.round(1),
        clicks: day[:clicks],
        bot_clicks: day[:bot_clicks],
        date: day[:date],
        empty: day[:clicks].zero?
      }
    end
  end

  def referrer_share_percent(referrer_clicks, total_referrer_clicks)
    return 0 if total_referrer_clicks <= 0

    ((referrer_clicks.to_f / total_referrer_clicks) * 100).round
  end
end
