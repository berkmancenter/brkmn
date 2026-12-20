# frozen_string_literal: true

module UrlSharing
  extend ActiveSupport::Concern

  # Each region and the associations it shows, loaded again before it is
  # drawn again.
  REFRESHABLE_REGIONS = {
    access_request_footer: :url_access_requests,
    access_requests: :url_access_requests,
    people_with_access: :url_collaborators,
    ownership: %i[user url_collaborators],
    revisions: :url_revisions
  }.freeze

  included do
    before_action :authenticate_user!
    before_action :load_url
  end

  private

  def load_url
    @url = Url.with_sharing_details.find(params[:url_id])
  end

  # The message box of the dialog the forms are in: the Share dialog here,
  # controllers of the other dialogs give their own.
  def feedback_region
    :sharing_feedback
  end

  def render_modal_error(message)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: feedback_stream(message, type: :error), status: :unprocessable_content
      end
      format.html do
        store_html_error(message)
        redirect_back_or_to urls_path
      end
    end
  end

  # The list opens the Share dialog again with the error. The other dialogs
  # have pages for links opened without JavaScript, they show the flash.
  def store_html_error(message)
    if feedback_region == :sharing_feedback
      flash[:modal_error] = {"url_id" => @url.id, "message" => message}
    else
      flash[:error] = message
    end
  end

  def render_modal_update(message, refresh:, extra_streams: [])
    regions = Array(refresh)
    reset_associations_for(regions)

    respond_to do |format|
      format.turbo_stream do
        streams = [feedback_stream(message, type: :notice)]
        streams.concat(regions.map { |region| region_stream(region) })
        streams.concat(Array(extra_streams))
        render turbo_stream: streams
      end
      format.html do
        flash[:notice] = message
        redirect_back_or_to urls_path
      end
    end
  end

  def reset_associations_for(regions)
    regions
      .flat_map { |region| Array(REFRESHABLE_REGIONS.fetch(region)) }
      .uniq
      .each { |association| @url.association(association).reset }
  end

  def feedback_stream(message, type:)
    turbo_stream.replace(
      helpers.dom_id(@url, feedback_region),
      partial: "urls/sharing_feedback",
      locals: {url: @url, message: message, type: type, region: feedback_region}
    )
  end

  def region_stream(region)
    REFRESHABLE_REGIONS.fetch(region)
    turbo_stream.replace(
      helpers.dom_id(@url, region),
      partial: "urls/#{region}",
      locals: {url: @url}
    )
  end
end
