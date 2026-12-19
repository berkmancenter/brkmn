# frozen_string_literal: true

class RedirectorController < ApplicationController
  def index
    code = params[:id].to_s
    return render_preview(code.delete_suffix("+")) if code.length > 1 && code.end_with?("+")

    url = Url.find_for_redirect(code)
    return invalid if url.nil?

    # Sending visitors to other sites is the point of a URL shortener. The
    # destination is validated as an http(s) URL when the link is saved.
    redirect_to url.to, allow_other_host: true
    UrlClickRecorder.record(url, request)
  rescue ActionController::Redirecting::UnsafeRedirectError
    invalid
  end

  def preview
    render_preview(params[:id].to_s)
  end

  def invalid
    render :invalid, status: :not_found
  end

  private

  def render_preview(code)
    @url = Url.includes(:tags).find_for_redirect(code)
    return invalid if @url.nil?

    @destination_uri = parse_destination_uri(@url.to)
    @page_title = "Preview #{@url.shortened} - #{REDIRECT_DOMAIN}"
    render :preview
  end

  def parse_destination_uri(value)
    URI.parse(value)
  rescue URI::InvalidURIError
    nil
  end
end
