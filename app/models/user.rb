# frozen_string_literal: true

require "securerandom"

# == Schema Information
#
# Table name: users
#
#  id                     :integer          not null, primary key
#  api_only               :boolean          default(FALSE), not null
#  confirmation_sent_at   :datetime
#  confirmation_token     :string
#  confirmed_at           :datetime
#  email                  :string(100)
#  encrypted_password     :string           default(""), not null
#  failed_attempts        :integer          default(0), not null
#  locked_at              :datetime
#  remember_created_at    :datetime
#  reset_password_sent_at :datetime
#  reset_password_token   :string
#  superadmin             :boolean          default(FALSE)
#  unconfirmed_email      :string
#  unlock_token           :string
#  username               :string(100)      not null
#  created_at             :datetime
#  updated_at             :datetime
#
# Indexes
#
#  index_users_on_email                 (email)
#  index_users_on_reset_password_token  (reset_password_token) UNIQUE
#  index_users_on_superadmin            (superadmin)
#  index_users_on_unlock_token          (unlock_token) UNIQUE
#  index_users_on_username              (username)
#

class User < ApplicationRecord
  before_validation :normalize_email

  has_many :urls, dependent: :nullify
  has_many :url_collaborators, dependent: :destroy
  has_many :granted_url_collaborations,
    class_name: "UrlCollaborator",
    foreign_key: :granted_by_id,
    dependent: :nullify,
    inverse_of: :granted_by
  has_many :shared_urls, through: :url_collaborators, source: :url
  has_many :url_access_requests, dependent: :destroy
  has_many :resolved_url_access_requests,
    class_name: "UrlAccessRequest",
    foreign_key: :resolved_by_id,
    dependent: :nullify,
    inverse_of: :resolved_by
  has_many :edited_urls,
    class_name: "Url",
    foreign_key: :last_edited_by_id,
    dependent: :nullify,
    inverse_of: :last_edited_by
  has_many :api_tokens, dependent: :destroy
  has_many :created_api_tokens,
    class_name: "ApiToken",
    foreign_key: :created_by_id,
    dependent: :nullify,
    inverse_of: :created_by
  has_many :revoked_api_tokens,
    class_name: "ApiToken",
    foreign_key: :revoked_by_id,
    dependent: :nullify,
    inverse_of: :revoked_by
  has_many :url_revisions,
    foreign_key: :edited_by_id,
    dependent: :nullify,
    inverse_of: :edited_by
  has_many :updated_app_settings,
    class_name: "AppSetting",
    foreign_key: :updated_by_id,
    dependent: :nullify,
    inverse_of: :updated_by

  if Rails.application.config.devise_auth_type == "cas"
    devise :cas_authenticatable, :rememberable
    before_validation :match_existing_user
    before_validation :set_username
  end

  if Rails.application.config.devise_auth_type == "saml"
    devise :saml_authenticatable, :rememberable
    before_validation :match_existing_user
    before_validation :set_username
  end

  if Rails.application.config.devise_auth_type == "headers"
    devise :rememberable
  end

  if Rails.application.config.devise_auth_type == "db"
    devise_modules = [
      :database_authenticatable, :registerable, :recoverable, :rememberable, :validatable, :confirmable, :lockable
    ]
    devise(*devise_modules)

    before_create :set_username

    # API-only accounts never use the website, so don't send them reset emails.
    def send_reset_password_instructions
      return if api_only?

      super
    end
  end

  validates :email, uniqueness: {case_sensitive: false}, allow_blank: true
  validates :username, uniqueness: true

  # External users created for API access can't sign in to the website.
  def active_for_authentication?
    super && !api_only?
  end

  def inactive_message
    api_only? ? :api_only : super
  end

  def locked?
    respond_to?(:access_locked?) ? access_locked? : locked_at.present?
  end

  def unconfirmed?
    !api_only? && respond_to?(:confirmed?) && !confirmed?
  end

  def unlock_account!
    if respond_to?(:unlock_access!)
      unlock_access!
    else
      update!(locked_at: nil, failed_attempts: 0, unlock_token: nil)
    end
  end

  # Called on every CAS sign-in. Signing in through SSO proves the person is a
  # member, so an API-only account becomes a regular one.
  def cas_extra_attributes=(extra_attributes)
    self.api_only = false
    extra_attributes.each do |name, value|
      case name.to_sym
      when :mail
        self.email = value
      end
    end
  end

  # Called on every SAML sign-in; see cas_extra_attributes= for api_only.
  def apply_saml_response(saml_response, auth_value)
    self.api_only = false
    assign_external_attributes(
      email: saml_value(saml_response, :email) || auth_value,
      username: saml_value(saml_response, :username) || saml_value(saml_response, :display_name)
    )
  end

  def saml_extra_attributes=(extra_attributes)
    assign_external_attributes(
      email: external_attribute_value(extra_attributes, :email, :mail),
      username: external_attribute_value(extra_attributes, :username, :uid, :display_name, :displayName, :name)
    )
  end

  def set_username
    self.username = email if username.blank?
  end

  def self.from_auth_headers(email:, name:)
    retries = 0

    begin
      normalized_email = normalize_email(email)
      user = lookup_by_email(normalized_email) || new(email: normalized_email)
      user.username = header_username(name.strip, user: user)
      user.api_only = false
      user.set_random_password
      user.skip_confirmation! if user.respond_to?(:skip_confirmation!) && !user.confirmed?
      # This runs on every request, so only write when something changed.
      user.save! if user.changed?
      user
    rescue ActiveRecord::RecordNotUnique
      raise if (retries += 1) > 1

      retry
    end
  end

  def self.lookup_by_email(value)
    normalized = normalize_email(value)
    where("LOWER(email) = ?", normalized).first if normalized.present?
  end

  def self.normalize_email(value)
    value.to_s.strip.downcase.presence
  end

  # Display names are not unique, usernames are. When another user already has
  # this name, fall back to the email address.
  def self.header_username(name, user:)
    return user.email if name.blank?

    name_taken = where(username: name).where.not(id: user.id).exists?
    name_taken ? user.email : name
  end

  def set_random_password
    return if encrypted_password.present?

    random_password = SecureRandom.base64(15)
    self.password = random_password if respond_to?(:password=)
    self.encrypted_password = random_password if encrypted_password.blank?
  end

  private

  def normalize_email
    self.email = self.class.normalize_email(email)
  end

  def assign_external_attributes(email: nil, username: nil)
    self.email = email if email.present?
    self.username = username if username.present? && self.username.blank?
    set_username
  end

  def saml_value(saml_response, key)
    normalize_external_value(saml_response.attribute_value_by_resource_key(key))
  end

  def external_attribute_value(attributes, *keys)
    keys.each do |key|
      value = normalize_external_value(attributes[key] || attributes[key.to_s])
      return value if value.present?
    end

    nil
  end

  def normalize_external_value(value)
    value = value.first if value.respond_to?(:first) && !value.is_a?(String)
    value.to_s.presence
  end

  def match_existing_user
    existing_user = self.class.lookup_by_email(email)

    unless existing_user.nil?
      # api_only is decided by the sign-in hooks above, not by the stored row.
      authenticated_username = username
      authenticated_api_only = api_only
      persisted_attributes = self.class.attributes_builder.build_from_database(
        existing_user.attributes_for_database
      )
      init_with_attributes(persisted_attributes)
      self.username = authenticated_username
      self.api_only = authenticated_api_only
    end

    set_random_password
  end
end
