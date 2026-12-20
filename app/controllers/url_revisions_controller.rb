# frozen_string_literal: true

class UrlRevisionsController < ApplicationController
  include UrlSharing

  def revert
    authorize! :update, @url
    revision = @url.url_revisions.find(params[:id])

    if @url.revert_to_revision!(revision, editor: current_user)
      destination_stream = turbo_stream.replace(
        helpers.dom_id(@url, :destination_cell),
        partial: "urls/destination_cell",
        locals: {url: @url}
      )
      render_modal_update(
        "Destination restored to #{revision.previous_to}.",
        refresh: :revisions,
        extra_streams: [destination_stream]
      )
    else
      render_modal_error(@url.errors.full_messages.to_sentence)
    end
  end

  private

  def feedback_region
    :history_feedback
  end
end
