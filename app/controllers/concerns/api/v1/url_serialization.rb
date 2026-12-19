# frozen_string_literal: true

module Api
  module V1
    module UrlSerialization
      extend ActiveSupport::Concern

      private

      def serialize_url(url)
        can_view_user_details = can?(:update, url)
        url_base_payload(url)
          .merge(url_user_details(url, can_view_user_details))
          .merge(
            owned_by_you: url.owned_by?(current_user),
            permissions: {
              update: writable? && can_view_user_details,
              destroy: writable? && can?(:destroy, url)
            },
            last_edited_at: url.last_edited_at,
            created_at: url.created_at,
            updated_at: url.updated_at
          )
      end

      def url_base_payload(url)
        {
          id: url.id,
          shortened: url.shortened,
          short_url: shortened_url(url.shortened),
          preview_url: preview_shortened_url(url.shortened),
          to: url.to,
          title: url.title,
          note: url.note,
          tags: url.tag_names,
          auto_generated: url.auto,
          clicks: url.clicks,
          bot_clicks: url.bot_clicks,
          last_clicked_at: url.last_clicked_at,
          qr_code_url: qr_api_v1_url_url(url)
        }
      end

      def url_user_details(url, allowed)
        return {} unless allowed

        {
          owner: user_summary(url.user),
          last_edited_by: user_summary(url.last_edited_by)
        }
      end

      def user_summary(user)
        user && {id: user.id, email: user.email}
      end
    end
  end
end
