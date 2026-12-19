# frozen_string_literal: true

class UrlReferrerClick < ApplicationRecord
  DIRECT = "direct"
  # Referer is set by the client, so the number of distinct hosts kept per
  # link is limited, the rest is counted together.
  OTHER = "other"
  MAX_DOMAINS_PER_URL = 50

  belongs_to :url

  validates :referrer_domain, presence: true, length: {maximum: 255}, uniqueness: {scope: :url_id}

  scope :top, ->(limit = 10) { order(clicks: :desc, referrer_domain: :asc).limit(limit) }
end
