# frozen_string_literal: true

class AppSetting < ApplicationRecord
  DEFAULT_RESERVED_SHORTCODES = %w[sidekiq settings preview . ..].freeze
  # Codes a short link could never be reached with, reserved also when the
  # editable list doesn't have them: mounted apps and redirect routes
  # (recognize_path doesn't see either) are served before the redirector,
  # browsers remove "." and ".." from paths.
  SYSTEM_RESERVED_SHORTCODES = %w[sidekiq settings . ..].freeze
  SPLIT_PATTERN = /[\s,]+/
  DEFAULT_FOOTER_TEXT = "Berkman Klein Center for Internet & Society"
  FOOTER_TEXT_MAX_LENGTH = 500
  # Seconds on the redirect page before it opens the destination, 0 redirects at once
  REDIRECT_COUNTDOWN_RANGE = 0..60

  belongs_to :updated_by, class_name: "User", optional: true, inverse_of: :updated_app_settings

  before_validation :normalize_text_fields

  validates :singleton_guard, inclusion: {in: [0]}
  # Only for edits in Site settings: a create runs from .current, where a
  # failed validation would break every redirect.
  validate :domain_lists_are_ascii, on: :update
  validates :footer_text, length: {maximum: FOOTER_TEXT_MAX_LENGTH}, on: :update
  validates :redirect_countdown_seconds,
    numericality: {
      only_integer: true,
      greater_than_or_equal_to: REDIRECT_COUNTDOWN_RANGE.min,
      less_than_or_equal_to: REDIRECT_COUNTDOWN_RANGE.max
    },
    on: :update

  def self.current
    find_by(singleton_guard: 0) || create_default!
  end

  # Called also inside other transactions (Url validation), the savepoint
  # keeps the outer transaction usable when the insert hits the unique index.
  def self.create_default!
    transaction(requires_new: true) { create!(default_attributes) }
  rescue ActiveRecord::RecordNotUnique
    find_by!(singleton_guard: 0)
  end

  def self.default_attributes
    {
      singleton_guard: 0,
      reserved_shortcodes: ENV["RESERVED_SHORTCODES"].presence || DEFAULT_RESERVED_SHORTCODES.join("\n"),
      blocked_domains: ENV["BLOCKED_DOMAINS"].to_s,
      allowed_domains: ENV["ALLOWED_DOMAINS"].to_s,
      case_insensitive_shortcodes: boolean_env("CASE_INSENSITIVE_SHORTCODES", default: true),
      filter_bot_clicks: boolean_env("FILTER_BOT_CLICKS", default: true),
      # Empty hides the footer, like an empty FOOTER_TEXT did before it was a setting
      footer_text: ENV.fetch("FOOTER_TEXT", DEFAULT_FOOTER_TEXT)
    }
  end

  def self.boolean_env(name, default:)
    return default if ENV[name].blank?

    ActiveModel::Type::Boolean.new.cast(ENV[name])
  end

  def self.normalize_host(value)
    raw = value.to_s.strip.downcase
    return "" if raw.blank?

    raw = raw.sub(%r{\Ahttps?://}, "")
    raw = raw.split(%r{[/?#]}, 2).first.to_s
    raw = raw.sub(/:\d+\z/, "")
    raw.sub(/\A\*?\./, "").delete_suffix(".")
  end

  def reserved_shortcodes_list
    parse_entries(reserved_shortcodes) { |entry| entry.strip.downcase }
  end

  def blocked_domains_list
    parse_entries(blocked_domains) { |entry| self.class.normalize_host(entry) }
  end

  def allowed_domains_list
    parse_entries(allowed_domains) { |entry| self.class.normalize_host(entry) }
  end

  def reserved_shortcode?(value)
    code = value.to_s.strip.downcase
    return false if code.blank?

    SYSTEM_RESERVED_SHORTCODES.include?(code) || reserved_shortcodes_list.include?(code)
  end

  def domain_blocked?(host)
    normalized = self.class.normalize_host(host)
    return false if normalized.blank?

    blocked_domains_list.any? { |domain| host_matches_domain?(normalized, domain) }
  end

  def domain_allowed?(host)
    domains = allowed_domains_list
    return true if domains.empty?

    normalized = self.class.normalize_host(host)
    return false if normalized.blank?

    domains.any? { |domain| host_matches_domain?(normalized, domain) }
  end

  private

  def normalize_text_fields
    self.reserved_shortcodes = reserved_shortcodes.to_s.strip
    self.blocked_domains = blocked_domains.to_s.strip
    self.allowed_domains = allowed_domains.to_s.strip
    self.footer_text = footer_text.to_s.strip
  end

  # Destinations are checked by their ASCII host (URI.parse doesn't accept
  # Unicode hosts), so a Unicode entry would never match anything.
  def domain_lists_are_ascii
    {blocked_domains: blocked_domains, allowed_domains: allowed_domains}.each do |attribute, value|
      next if value.to_s.ascii_only?

      errors.add(attribute, "must use the ASCII (punycode, xn--...) form of internationalized domains")
    end
  end

  def parse_entries(text)
    text.to_s.split(SPLIT_PATTERN).filter_map do |entry|
      normalized = yield(entry)
      normalized.presence
    end.uniq
  end

  def host_matches_domain?(host, domain)
    host == domain || host.end_with?(".#{domain}")
  end
end
