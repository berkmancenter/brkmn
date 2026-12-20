# frozen_string_literal: true

class UrlOwnershipController < ApplicationController
  include UrlSharing

  # Opens from the row's menu as a dialog (Turbo Stream), the page is for
  # links opened without JavaScript.
  def edit
    authorize! :transfer_ownership, @url

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.update(
          helpers.dom_id(@url, :menu_dialog),
          partial: "urls/ownership_panel",
          locals: {url: @url}
        )
      end
      format.html
    end
  end

  def update
    authorize! :transfer_ownership, @url
    new_owner = find_user
    error_message = transfer_error(new_owner)
    return render_modal_error(error_message) if error_message.present?

    keep_as_editor = ActiveModel::Type::Boolean.new.cast(params.fetch(:keep_previous_owner_as_editor, true))
    previous_owner = @url.transfer_ownership_to!(
      new_owner,
      by: current_user,
      keep_previous_owner_as_editor: keep_as_editor
    )
    notify_new_owner(new_owner, previous_owner)
    message = "#{new_owner.email || new_owner.username} is now the owner of this link."

    if can?(:transfer_ownership, @url)
      render_modal_update(message, refresh: :ownership)
    else
      redirect_to_list(message)
    end
  rescue ActiveRecord::RecordInvalid => e
    # An old link that doesn't pass the validations of today.
    render_modal_error("Ownership could not be transferred: #{e.record.errors.full_messages.to_sentence}")
  end

  private

  def feedback_region
    :ownership_feedback
  end

  # The previous owner can't open the ownership page any more, so from there
  # they go to the list.
  def redirect_to_list(message)
    if opened_from_ownership_page?
      redirect_to urls_path, notice: message, status: :see_other
    else
      redirect_back_or_to urls_path, notice: message, status: :see_other
    end
  end

  def opened_from_ownership_page?
    URI.parse(request.referer.to_s).path == edit_url_ownership_path(@url)
  rescue URI::InvalidURIError
    false
  end

  # "Make owner" next to an editor sends the editor's user id: users
  # signed in with SSO can have no email, and emails are not unique.
  def find_user
    return find_collaborator(params[:user_id]) if params[:user_id].present?

    email = params[:email].to_s.strip.downcase
    return if email.blank?

    User.where("LOWER(email) = ?", email).first
  end

  def find_collaborator(user_id)
    id = Integer(user_id.to_s, exception: false)
    @url.url_collaborators.find { |collaboration| collaboration.user_id == id }&.user
  end

  def transfer_error(new_owner)
    if new_owner.blank? && params[:user_id].present?
      "That user is no longer an editor of this link."
    elsif new_owner.blank?
      "No user was found with that email address."
    elsif @url.owned_by?(new_owner)
      "That user already owns this link."
    end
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
