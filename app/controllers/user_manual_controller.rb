# frozen_string_literal: true

# The user manual inside the app (Help in the header), with its pictures.
# Not HelpController: the controller name is a class of the page's body, and
# Bulma styles .help as the small text below a form field.
class UserManualController < ApplicationController
  before_action :authenticate_user!

  def show
    @manual = UserManual.new(image_path: ->(path) { user_manual_image_path(path) })
    @page_title = "#{@manual.title} - #{REDIRECT_DOMAIN}"
  end

  def image
    file = UserManual.image_file(params[:path].to_s)
    return head :not_found unless file

    expires_in 1.hour
    send_file file, type: Rack::Mime.mime_type(file.extname), disposition: "inline"
  end
end
