# frozen_string_literal: true

class UrlDailyClick < ApplicationRecord
  belongs_to :url

  validates :clicked_on, presence: true, uniqueness: {scope: :url_id}

  scope :since, ->(date) { where(clicked_on: date..).order(:clicked_on) }
end
