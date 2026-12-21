# frozen_string_literal: true

class Url < ApplicationRecord
  include UrlTagging
  include UrlFiltering

  SHORTCODE_MAX_LENGTH = 255

  SHARING_ASSOCIATIONS = [
    :user,
    :tags,
    {url_collaborators: :user, url_access_requests: :user}
  ].freeze

  # One or more http(s):// at the start, e.g. "https://http://example.com".
  LEADING_PROTOCOLS = %r{\A(?:https?://)+}i
  OTHER_SCHEME = %r{\A[a-z][a-z0-9+.-]*://}i

  belongs_to :user, optional: true
  belongs_to :last_edited_by, class_name: "User", optional: true, inverse_of: :edited_urls

  has_many :url_collaborators, dependent: :destroy
  has_many :collaborators, through: :url_collaborators, source: :user
  has_many :url_access_requests, dependent: :destroy
  has_many :url_revisions, dependent: :destroy
  has_many :url_daily_clicks, dependent: :destroy
  has_many :url_referrer_clicks, dependent: :destroy

  before_create :generate_url

  validates :to, length: {maximum: 10.kilobytes}, allow_blank: false
  validates :to, presence: true
  validates :title, length: {maximum: 255}
  validates :note, length: {maximum: 2_000}
  validate :validate_destination
  validates :shortened, length: {maximum: SHORTCODE_MAX_LENGTH}, allow_blank: true
  validates :shortened, shortcode: true, on: %i[create update]

  scope :auto, -> { where(auto: true) }
  scope :with_sharing, -> { includes(*SHARING_ASSOCIATIONS) }
  scope :with_sharing_details, -> { with_sharing.includes(:last_edited_by, {url_revisions: :edited_by}) }

  def self.mine(user)
    shared_url_ids = UrlCollaborator.where(user_id: user.id).select(:url_id)
    where(user_id: user.id).or(where(id: shared_url_ids))
  end

  def self.not_mine(user)
    where.not(id: mine(user).select(:id))
  end

  def self.find_for_redirect(code)
    return nil if code.blank?

    exact = find_by(shortened: code)
    return exact if exact.present?
    return nil unless AppSetting.current.case_insensitive_shortcodes?

    where("LOWER(shortened) = LOWER(?)", code).order(:id).first
  end

  def owned_by?(candidate)
    candidate.present? && user_id == candidate.id
  end

  def editable_by?(candidate)
    return false if candidate.blank?

    candidate.superadmin? || owned_by?(candidate) ||
      url_collaborators.any? { |collaboration| collaboration.user_id == candidate.id }
  end

  # The savepoint keeps an outer transaction (ownership transfer) usable when
  # the insert hits the unique index.
  def grant_edit_access_to(collaborator, granted_by:)
    UrlCollaborator.transaction(requires_new: true) do
      url_collaborators.create_with(granted_by: granted_by).find_or_create_by!(user: collaborator)
    end
  rescue ActiveRecord::RecordNotUnique
    url_collaborators.find_by!(user: collaborator)
  end

  def transfer_ownership_to!(new_owner, by:, keep_previous_owner_as_editor: true)
    raise ArgumentError, "New owner must be present" if new_owner.blank?

    previous_owner = user
    transaction do
      url_collaborators.where(user_id: new_owner.id).destroy_all
      url_access_requests.pending.where(user_id: new_owner.id).find_each do |request|
        request.resolve!(:approved, by: by)
      end
      update!(user: new_owner)
      if keep_previous_owner_as_editor && previous_owner.present? && previous_owner != new_owner
        grant_edit_access_to(previous_owner, granted_by: by)
      end
    end
    previous_owner
  end

  def update_with_editor(attributes, editor:)
    assign_attributes(attributes)
    destination_changed = will_save_change_to_to?
    previous_destination = to_was
    return false unless valid?

    transaction do
      if destination_changed
        self.last_edited_by = editor
        self.last_edited_at = Time.current
      end

      save!
      if destination_changed && previous_destination.present?
        url_revisions.create!(previous_to: previous_destination, new_to: to, edited_by: editor)
      end
    end
    true
  rescue ActiveRecord::RecordInvalid
    false
  end

  def revert_to_revision!(revision, editor:)
    update_with_editor({to: revision.previous_to}, editor: editor)
  end

  def daily_click_series(days: 30)
    days = days.to_i.clamp(1, 365)
    start_date = Time.current.utc.to_date - (days - 1).days
    by_date = url_daily_clicks.since(start_date).index_by(&:clicked_on)

    (start_date..Time.current.utc.to_date).map do |date|
      record = by_date[date]
      {
        date: date,
        clicks: record&.clicks || 0,
        bot_clicks: record&.bot_clicks || 0
      }
    end
  end

  # Don't let shortcodes be overwritten with blank data.
  def shortened=(value)
    return if value.blank?

    super
  end

  # Ensure protocol appears exactly once at the start. Only the start is
  # touched, URLs in the query (?next=https://...) stay as they are.
  def to=(value)
    value = normalize_destination(value) if value.is_a?(String) && value.present?

    super
  end

  def title=(value)
    super(value.is_a?(String) ? value.strip.presence : value)
  end

  def note=(value)
    super(value.is_a?(String) ? value.strip.presence : value)
  end

  private

  def validate_destination
    return if to.blank?

    uri = parsed_destination_uri
    # Browsers decode a percent-encoded host (%65vil.com is evil.com), the
    # domain rules would only see the encoded one.
    unless uri.is_a?(URI::HTTP) && uri.host.present? && uri.host.exclude?("%")
      errors.add(:to, "must be a valid url")
      return
    end

    if protected_destination_host?(uri.host)
      errors.add(:to, "cannot be 'localhost' or '#{REDIRECT_DOMAIN}'.")
    end

    # Domain rules can change after a link was saved, a link to a now blocked
    # domain must still allow a new owner, title, note or tags.
    validate_destination_domain(uri.host) if new_record? || will_save_change_to_to?
  end

  def validate_destination_domain(host)
    settings = AppSetting.current
    if settings.domain_blocked?(host)
      errors.add(:to, "points to a blocked domain (#{host.downcase}).")
    elsif !settings.domain_allowed?(host)
      errors.add(:to, "must point to an allowed domain.")
    end
  end

  def protected_destination_host?(host)
    normalized_host = AppSetting.normalize_host(host)
    protected_hosts = ["localhost", AppSetting.normalize_host(REDIRECT_DOMAIN)]
    protected_hosts.include?(normalized_host)
  end

  def parsed_destination_uri
    URI.parse(to.to_s)
  rescue URI::InvalidURIError
    nil
  end

  def normalize_destination(value)
    value = value.strip
    leading = value[LEADING_PROTOCOLS]
    rest = value.delete_prefix(leading.to_s)

    if leading
      "#{leading.scan(%r{https?://}i).last.downcase}#{rest}"
    elsif rest.match?(OTHER_SCHEME)
      rest # ftp:// and friends, left for the validation to reject
    else
      "https://#{rest}"
    end
  end

  def generate_url
    if shortened.present?
      self.auto = false
    else
      self.auto = true
      self.shortened = create_shortcode
    end
  end

  def create_shortcode
    shortened = random_shortcode
    shortened = random_shortcode until Url.where("LOWER(shortened) = LOWER(?)", shortened).empty?
    shortened
  end

  def random_shortcode
    (0...6).map { rand(65..90).chr }.join
  end
end
