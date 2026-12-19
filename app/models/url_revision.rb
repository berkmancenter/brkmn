# frozen_string_literal: true

class UrlRevision < ApplicationRecord
  belongs_to :url
  belongs_to :edited_by, class_name: "User", optional: true, inverse_of: :url_revisions

  validates :previous_to, presence: true, length: {maximum: 10.kilobytes}
  validates :new_to, presence: true, length: {maximum: 10.kilobytes}

  scope :recent, -> { order(created_at: :desc, id: :desc) }
end
