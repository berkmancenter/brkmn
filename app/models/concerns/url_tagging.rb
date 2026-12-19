# frozen_string_literal: true

module UrlTagging
  extend ActiveSupport::Concern

  MAX_TAGS = 20

  included do
    has_many :url_tags, dependent: :destroy
    has_many :tags, through: :url_tags

    validate :validate_pending_tags
    after_save :sync_tags
  end

  def tag_names
    return @pending_tag_names unless @pending_tag_names.nil?

    tags.map(&:name).sort
  end

  def tag_names=(values)
    @pending_tag_names = Array(values).filter_map { |raw| Tag.normalize(raw).presence }.uniq
  end

  def tag_list
    return @pending_tag_list_input unless @pending_tag_list_input.nil?

    tag_names.join(", ")
  end

  def tag_list=(value)
    @pending_tag_list_input = value.to_s
    self.tag_names = value.to_s.split(",")
  end

  private

  def validate_pending_tags
    return if @pending_tag_names.nil?

    if @pending_tag_names.size > MAX_TAGS
      errors.add(:tags, "can have at most #{MAX_TAGS} tags")
    end

    if @pending_tag_names.any? { |name| name.length > Tag::MAX_NAME_LENGTH }
      errors.add(:tags, "must be #{Tag::MAX_NAME_LENGTH} characters or fewer")
    end
  end

  def sync_tags
    return if @pending_tag_names.nil?

    resolved_tags = @pending_tag_names.map { |name| find_or_create_tag(name) }
    self.tags = resolved_tags
    @pending_tag_names = nil
    @pending_tag_list_input = nil
  end

  # Runs in after_save, inside the save transaction: the savepoint keeps it
  # usable when two saves create the same new tag at the same time.
  def find_or_create_tag(name)
    Tag.transaction(requires_new: true) { Tag.find_or_create_by!(name: name) }
  rescue ActiveRecord::RecordNotUnique
    Tag.find_by!(name: name)
  end
end
