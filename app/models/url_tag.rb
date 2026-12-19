# frozen_string_literal: true

class UrlTag < ApplicationRecord
  belongs_to :url
  belongs_to :tag

  validates :tag_id, uniqueness: {scope: :url_id}
end
