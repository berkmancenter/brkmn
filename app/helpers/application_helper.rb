# frozen_string_literal: true

module ApplicationHelper
  # The sort is the same for both lists. The link keeps the search and page
  # size, both lists start on the first page, and it jumps back to the list
  # (`list` is its id).
  def sortable(column, title = nil, list: nil)
    title ||= column.titleize
    css_class = column == sort_column ? "current #{sort_direction}" : nil
    direction = column == sort_column && sort_direction == 'asc' ? 'desc' : 'asc'
    link_to title,
      params.permit(:search, :tag, :clicks, :code_type, :ownership, :per_page)
        .merge(sort: column, direction: direction, anchor: list),
      class: css_class
  end

  # Destination to pre-fill in the add form (the bookmarklet passes url[to]).
  # Anything that isn't a plain string, like ?url=foo, is ignored.
  def new_url_destination
    url_params = params[:url]
    destination = url_params[:to] if url_params.respond_to?(:key?)
    destination.is_a?(String) && destination.present? ? destination : 'https://'
  end

  # The header's sign out link with its icon. None with header auth, the
  # auth proxy signs people in and out.
  def sign_out_link
    path, data = case Rails.application.config.devise_auth_type
                 when "headers" then return
                 when "cas" then [cas_logout_users_path, {turbo: false}]
                 else [destroy_user_session_path, {turbo_method: :delete}]
                 end

    link_to path, data: data, class: "header-items-item-sign-out" do
      tag.span(image_tag("sign_out.svg", alt: "")) + tag.span("Sign out")
    end
  end

  # How many items a list has (all pages together, with the filters), next to
  # its heading. `id` lets a Turbo Stream replace it when the list changes.
  def list_count(count, id: nil)
    tag.span(number_with_delimiter(count), id: id, class: "list-count")
  end

  # The site settings for this page: the layout (footer, logo) asks more than once
  def site_settings
    @site_settings ||= AppSetting.current
  end

  def viewing_mode
    cookies[:viewing_mode] || 'modern'
  end

  def user_display_name(user, fallback: "Unknown user")
    user&.username.presence || user&.email.presence || fallback
  end

  def user_email_address(user, fallback: "Email unavailable")
    user&.email.presence || fallback
  end

  def user_email_initial(user)
    user_email_address(user, fallback: "?").first.upcase
  end

  def ordered_url_collaborators(url)
    url.url_collaborators.sort_by { |collaboration| collaboration.user.email.to_s.downcase }
  end

  def current_url_access_request(url)
    url.url_access_requests.find { |request| request.user_id == current_user.id }
  end

  def modal_error_for(url)
    modal_error = flash[:modal_error]
    return unless modal_error.is_a?(Hash) && modal_error["url_id"].to_i == url.id

    modal_error["message"]
  end

  def visible_flash_messages
    flash.reject { |name, _message| name.to_sym == :modal_error }
  end
end
