# frozen_string_literal: true

class RedirectorController < ApplicationController
  def index
    code = params[:id].to_s
    return render_preview(code.delete_suffix("+")) if code.length > 1 && code.end_with?("+")

    url = Url.find_for_redirect(code)
    return invalid if url.nil?

    settings = AppSetting.current
    return render_redirect_page(url, settings) if redirect_page?(url, settings)

    # Sending visitors to other sites is the point of a URL shortener. The
    # destination is validated as an http(s) URL when the link is saved.
    redirect_to url.to, allow_other_host: true
    UrlClickRecorder.record(url, request, settings: settings)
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

  # Browsers see where the link leads and go on after a countdown. Bots and
  # link-preview unfurlers (Slack shows the destination's own preview), HEAD
  # checks and clients that don't ask for HTML (curl, scripts) are redirected
  # at once, like when the countdown is 0.
  def redirect_page?(url, settings)
    return false unless settings.redirect_countdown_seconds.positive?
    return false if BotDetector.bot?(request)
    return false unless request.headers["Accept"].to_s.include?("text/html")

    web_destination?(parse_destination_uri(url.to))
  end

  def render_redirect_page(url, settings)
    @url = url
    @destination_uri = parse_destination_uri(url.to)
    @countdown_seconds = settings.redirect_countdown_seconds
    @page_title = "Redirecting to #{@destination_uri.host} - #{REDIRECT_DOMAIN}"
    render :redirect
    UrlClickRecorder.record(url, request, settings: settings)
  end

  def web_destination?(uri)
    uri.is_a?(URI::HTTP) && uri.host.present?
  end

  def parse_destination_uri(value)
    URI.parse(value)
  rescue URI::InvalidURIError
    nil
  end
end
