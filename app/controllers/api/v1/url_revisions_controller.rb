# frozen_string_literal: true

module Api
  module V1
    class UrlRevisionsController < BaseController
      include Api::V1::UrlSerialization

      before_action :require_write_access!, only: :revert
      before_action :load_url

      def index
        authorize! :update, @url
        revisions = @url.url_revisions.includes(:edited_by).recent.limit(50)

        render json: {
          revisions: revisions.map { |rev| serialize_revision(rev) }
        }
      end

      def revert
        authorize! :update, @url
        revision = @url.url_revisions.find(params[:id])

        if @url.revert_to_revision!(revision, editor: current_user)
          render json: {url: serialize_url(@url.reload)}
        else
          render_validation_errors(@url.errors)
        end
      end

      private

      def load_url
        @url = Url.includes(:user, :last_edited_by, :url_collaborators, :tags).find(params[:url_id])
      end

      def serialize_revision(revision)
        {
          id: revision.id,
          previous_to: revision.previous_to,
          new_to: revision.new_to,
          edited_by: user_summary(revision.edited_by),
          created_at: revision.created_at
        }
      end
    end
  end
end
