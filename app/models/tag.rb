# frozen_string_literal: true

class Tag < ApplicationRecord
  NAME_FORMAT = /\A[a-z0-9][a-z0-9_-]*\z/
  MAX_NAME_LENGTH = 50

  has_many :url_tags, dependent: :destroy
  has_many :urls, through: :url_tags

  before_validation :normalize_name

  validates :name,
    presence: true,
    uniqueness: true,
    length: {maximum: MAX_NAME_LENGTH},
    format: {with: NAME_FORMAT}

  scope :alphabetical, -> { order(:name) }

  def self.normalize(value)
    value.to_s
      .strip
      .downcase
      .gsub(/\s+/, "-")
      .gsub(/[^a-z0-9_-]/, "")
      .gsub(/\A[-_]+|[-_]+\z/, "")
  end

  private

  def normalize_name
    self.name = self.class.normalize(name)
  end
end
