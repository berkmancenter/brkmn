# frozen_string_literal: true

module Api
  module V1
    class UrlCollaboratorsController < BaseController
      include Api::V1::UrlSerialization

      before_action :require_write_access!, only: %i[create destroy]
      before_action :load_url

      def index
        authorize! :update, @url
        collaborators = @url.url_collaborators.includes(:user, :granted_by).sort_by { |c| c.user.email.to_s.downcase }

        render json: {
          owner: user_summary(@url.user),
          collaborators: collaborators.map { |c| serialize_collaborator(c) }
        }
      end

      def create
        authorize! :share, @url
        email = collaborator_email
        return render_error(:bad_request, "bad_request", "Missing parameter: email.") if email.blank?

        user = User.where("LOWER(email) = ?", email).first
        return render_email_error("No user was found with that email address.") if user.blank?
        return render_email_error("The owner already has full access to this link.") if @url.owned_by?(user)

        collaboration = @url.grant_edit_access_to(user, granted_by: current_user)
        if collaboration.previously_new_record? && user.email.present?
          UrlCollaboratorMailer.with(url: @url, user: user).grant_notification.deliver_later
        end
        @url.url_access_requests.find_by(user: user)&.resolve!(:approved, by: current_user)

        status = collaboration.previously_new_record? ? :created : :ok
        render json: {collaborator: serialize_collaborator(collaboration)}, status: status
      end

      def destroy
        authorize! :share, @url
        collaboration = @url.url_collaborators.includes(:user).find(params[:id])
        user = collaboration.user

        collaboration.destroy!
        @url.url_access_requests.pending.where(user: user).find_each do |request|
          request.resolve!(:denied, by: current_user)
        end
        if user.email.present?
          UrlCollaboratorMailer.with(url: @url, user: user).removal_notification.deliver_later
        end
        head :no_content
      end

      private

      def load_url
        @url = Url.includes(:user, :url_collaborators).find(params[:url_id])
      end

      def collaborator_email
        nested = params[:collaborator]
        raw = nested.is_a?(ActionController::Parameters) ? nested[:email] : params[:email]
        raw.to_s.strip.downcase
      end

      def render_email_error(message)
        render_error(:unprocessable_content, "validation_failed", message, details: {email: [message]})
      end

      def serialize_collaborator(collaboration)
        {
          id: collaboration.id,
          user: user_summary(collaboration.user),
          granted_by: user_summary(collaboration.granted_by),
          created_at: collaboration.created_at
        }
      end
    end
  end
end
