# frozen_string_literal: true

module Api
  module V1
    class UrlOwnershipController < BaseController
      include Api::V1::UrlSerialization

      before_action :require_write_access!
      before_action :load_url

      def update
        authorize! :transfer_ownership, @url
        email = ownership_email
        return render_error(:bad_request, "bad_request", "Missing parameter: email.") if email.blank?

        new_owner = User.where("LOWER(email) = ?", email).first
        return render_email_error("No user was found with that email address.") if new_owner.blank?
        return render_email_error("That user already owns this link.") if @url.owned_by?(new_owner)

        previous_owner = @url.transfer_ownership_to!(
          new_owner,
          by: current_user,
          keep_previous_owner_as_editor: keep_previous_owner_as_editor?
        )
        notify_new_owner(new_owner, previous_owner)
        @url.reload

        render json: {url: serialize_url(@url)}
      rescue ActiveRecord::RecordInvalid => e
        # An old link that doesn't pass the validations of today.
        render_transfer_error(e.record)
      end

      private

      def load_url
        @url = Url.includes(:user, :last_edited_by, :url_collaborators, :tags).find(params[:url_id])
      end

      def ownership_payload
        params[:ownership].is_a?(ActionController::Parameters) ? params[:ownership] : params
      end

      def ownership_email
        ownership_payload[:email].to_s.strip.downcase
      end

      def keep_previous_owner_as_editor?
        value = ownership_payload[:keep_previous_owner_as_editor]
        return true if value.nil?

        ActiveModel::Type::Boolean.new.cast(value)
      end

      def render_transfer_error(record)
        render_error(
          :unprocessable_content,
          "validation_failed",
          "Ownership could not be transferred: #{record.errors.full_messages.to_sentence}",
          details: record.errors.to_hash
        )
      end

      def render_email_error(message)
        render_error(:unprocessable_content, "validation_failed", message, details: {email: [message]})
      end

      def notify_new_owner(new_owner, previous_owner)
        return if new_owner.email.blank?

        UrlCollaboratorMailer.with(
          url: @url,
          user: new_owner,
          previous_owner: previous_owner,
          transferred_by: current_user
        ).ownership_transfer_notification.deliver_later
      end
    end
  end
end
