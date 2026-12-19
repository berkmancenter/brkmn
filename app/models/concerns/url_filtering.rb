# frozen_string_literal: true

module UrlFiltering
  extend ActiveSupport::Concern

  CLICKS_FILTERS = %w[zero positive].freeze
  CODE_TYPES = %w[custom auto].freeze
  OWNERSHIP_FILTERS = %w[owned shared orphaned].freeze

  class_methods do
    def search(search)
      return all if search.blank?

      pattern = "%#{sanitize_sql_like(search.to_s)}%"
      where(
        'lower(shortened) like lower(:pattern) OR lower("to") like lower(:pattern) ' \
        "OR lower(COALESCE(title, '')) like lower(:pattern) " \
        "OR lower(COALESCE(note, '')) like lower(:pattern) " \
        "OR EXISTS (SELECT 1 FROM url_tags INNER JOIN tags ON tags.id = url_tags.tag_id " \
        "WHERE url_tags.url_id = urls.id AND lower(tags.name) like lower(:pattern))",
        pattern: pattern
      )
    end

    def tagged_with(tag_name)
      normalized = Tag.normalize(tag_name)
      return all if normalized.blank?

      where(
        "EXISTS (SELECT 1 FROM url_tags INNER JOIN tags ON tags.id = url_tags.tag_id " \
        "WHERE url_tags.url_id = urls.id AND tags.name = ?)",
        normalized
      )
    end

    def by_clicks_filter(filter)
      case filter.to_s
      when "zero" then where(clicks: [nil, 0])
      when "positive" then where("clicks > 0")
      else all
      end
    end

    def by_code_type(code_type)
      case code_type.to_s
      when "auto" then where(auto: true)
      when "custom" then where(auto: false)
      else all
      end
    end

    def owned_by_user(user)
      where(user_id: user.id)
    end

    def shared_with_user(user)
      shared_url_ids = UrlCollaborator.where(user_id: user.id).select(:url_id)
      where(id: shared_url_ids).where("user_id IS NULL OR user_id != ?", user.id)
    end

    def orphaned
      where(user_id: nil)
    end

    def apply_filters(filters = {})
      relation = all
      relation = relation.search(filters[:search]) if filters[:search].present?
      relation = relation.tagged_with(filters[:tag]) if filters[:tag].present?
      relation = relation.by_clicks_filter(filters[:clicks]) if filters[:clicks].present?
      relation = relation.by_code_type(filters[:code_type]) if filters[:code_type].present?
      relation
    end
  end
end
