# frozen_string_literal: true

class UrlsController < ApplicationController
  include UrlListing

  before_action :authenticate_user!

  def bookmarklet
    @page_title = "Shorten a URL - #{REDIRECT_DOMAIN}"
  end

  def show
    @url = Url.includes(:tags).find(url_params[:id])
  end

  def index
    @page_title = "Shorten a URL - #{REDIRECT_DOMAIN}"

    search = url_params[:search]&.strip&.tr(" ", "-")
    return redirect_to search_urls_path(active_filters.merge(search: search)) if search.present?

    hilite
    load_url_lists
  end

  def search
    @page_title = "Shorten a URL - #{REDIRECT_DOMAIN}"

    hilite
    load_url_lists
    render "index"
  end

  def check_shortcode
    code = params[:shortened].to_s.strip
    if code.blank?
      return render json: {available: true, status: "empty", message: "A random 6-letter code will be generated."}
    end

    candidate = Url.new(shortened: code, to: "https://example.com")
    ShortcodeValidator.new(attributes: [:shortened]).validate_each(candidate, :shortened, code)

    if candidate.errors[:shortened].empty?
      render json: {available: true, status: "available", message: "Available"}
    else
      render json: shortcode_unavailable_payload(candidate.errors[:shortened].first)
    end
  end

  def bulk
    @page_title = "Bulk import URLs - #{REDIRECT_DOMAIN}"
    @csv_text = ""
  end

  def bulk_create
    @page_title = "Bulk import URLs - #{REDIRECT_DOMAIN}"
    raw_input = bulk_input
    @bulk_result = BulkUrlImporter.import_csv(raw_input, user: current_user)
    @csv_text = if raw_input.to_s.bytesize > BulkUrlImporter::MAX_CSV_BYTES
                  ""
                else
                  BulkUrlImporter.normalize_text(raw_input)
                end
    status = @bulk_result.valid? ? :ok : :unprocessable_content
    render :bulk, status: status
  end

  def bulk_template
    send_data BulkUrlImporter.sample_csv,
      type: "text/csv; charset=utf-8",
      disposition: "attachment",
      filename: "brkmn-bulk-template.csv"
  end

  def create
    @url = Url.new(create_url_params.merge(user: current_user))
    saved = save_url

    respond_to do |f|
      f.turbo_stream { render_create_turbo_stream(saved) }
      f.html { render_create_html(saved) }
    end
  end

  # The Edit button loads the form as a dialog into the link's row (Turbo
  # Stream), the edit page is for links opened without JavaScript.
  def edit
    @url = Url.includes(:url_collaborators, :last_edited_by, :tags).find(params[:id])
    authorize! :update, @url

    respond_to do |format|
      format.turbo_stream { render turbo_stream: edit_dialog_stream }
      format.html
    end
  end

  def details
    @url = Url.with_sharing.find(params[:id])
    authorize! :read, @url

    render partial: "urls/details_dialog", locals: {url: @url}
  end

  # Statistics and History open from the row's menu as dialogs (Turbo
  # Stream), their pages are for links opened without JavaScript.
  def stats
    @url = Url.includes(:url_daily_clicks, :url_referrer_clicks).find(params[:id])
    authorize! :read, @url

    respond_to do |format|
      format.turbo_stream { render turbo_stream: menu_dialog_stream("urls/stats_panel") }
      format.html
    end
  end

  def history
    @url = Url.with_sharing_details.find(params[:id])
    authorize! :update, @url

    respond_to do |format|
      format.turbo_stream { render turbo_stream: menu_dialog_stream("urls/history_panel") }
      format.html
    end
  end

  def update
    @url = Url.includes(:url_collaborators, :tags).find(params[:id])
    authorize! :update, @url

    saved = @url.update_with_editor(update_url_params, editor: current_user)

    respond_to do |format|
      format.turbo_stream { saved ? render(turbo_stream: row_stream) : render_edit_dialog_errors }
      format.html { saved ? redirect_to(urls_path) : render("edit") }
    end
  end

  def destroy
    @url = Url.find(params[:id])
    authorize! :destroy, @url
    @url.destroy
    respond_to do |format|
      # Back to the same pages of both lists, not to the first ones.
      format.html { redirect_back_or_to urls_path }
    end
  end

  def qr
    @url = Url.find(params[:id])
    # PNG first: a request with "Accept: */*" (fetch in the QR dialog, curl)
    # gets the first format, the Turbo request asks for turbo_stream itself.
    respond_to do |format|
      format.png { send_qr_png(@url) }
      format.svg { send_qr_svg(@url) }
      format.turbo_stream { render turbo_stream: qr_dialog_stream }
      format.any { send_qr_png(@url) }
    end
  end

  private

  # A missing or malformed url param is a 400 Bad Request, not a crash.
  def create_url_params
    params.expect(url: %i[shortened to title note tag_list])
  end

  def update_url_params
    params.expect(url: %i[to title note tag_list])
  end

  def render_create_html(saved)
    if saved
      flash[:notice] = "Shortened URL (#{root_url}#{@url.shortened}) was successfully created."
    else
      logger.warn(@url.errors.inspect)
      flash[:error] = "ERROR: #{@url.errors.full_messages.to_sentence}"
    end
    redirect_to urls_path
  end

  def render_create_turbo_stream(saved)
    if saved && params[:from_bookmarklet].present?
      flash[:notice] = "Shortened URL (#{root_url}#{@url.shortened}) was successfully created."
      return redirect_to(urls_path, status: :see_other)
    end

    return render_created_url_streams if saved

    logger.warn(@url.errors.inspect)
    render(
      turbo_stream: turbo_stream.replace(
        "add_url_form",
        partial: "shared/add_url",
        locals: {new_url: @url, from_bookmarklet: params[:from_bookmarklet].present?}
      ),
      status: :unprocessable_content
    )
  end

  # An empty form and the first list drawn again. The form sends the list's
  # filters, so the list stays filtered (or isn't on the page at all).
  def render_created_url_streams
    hilite
    notice = "Shortened URL (#{root_url}#{@url.shortened}) was successfully created."
    streams = [
      turbo_stream.replace("add_url_form", partial: "shared/add_url", locals: {new_url: Url.new, notice: notice})
    ]
    scope = my_urls_scope
    if scope
      @my_urls = organized(scope.apply_filters(active_filters), :my_page)
      streams << turbo_stream.replace(
        "my_urls_wrapper",
        partial: "urls/my_urls_wrapper",
        locals: {urls: @my_urls, changed_id: @url.id}
      )
      streams << turbo_stream.replace("my_urls_count", helpers.list_count(@my_urls.total_entries, id: "my_urls_count"))
    end
    render turbo_stream: streams
  end

  def edit_dialog_stream
    turbo_stream.update(helpers.dom_id(@url, :edit_dialog), partial: "urls/edit_dialog", locals: {url: @url})
  end

  def qr_dialog_stream
    turbo_stream.update(helpers.dom_id(@url, :qr_dialog), partial: "urls/qr_dialog", locals: {url: @url})
  end

  def menu_dialog_stream(partial)
    turbo_stream.update(helpers.dom_id(@url, :menu_dialog), partial: partial, locals: {url: @url})
  end

  def render_edit_dialog_errors
    render turbo_stream: edit_dialog_stream, status: :unprocessable_content
  end

  # The saved link's row, drawn again and highlighted. Replacing it also
  # removes the dialog in it, so the dialog closes and both lists stay on
  # their pages.
  def row_stream
    url = Url.with_sharing.find(@url.id)
    turbo_stream.replace(helpers.dom_id(url, :row), partial: "urls/url_list", locals: {url_list: url, changed: true})
  end

  # The unique index catches two people taking the same code at the same time.
  def save_url
    @url.save
  rescue ActiveRecord::RecordNotUnique
    @url.errors.add(:shortened, "(#{@url.shortened}) is already in use. Please choose another.")
    false
  end

  def send_qr_png(url)
    size = ShortUrlQrCode.normalize_size(params[:size])
    disposition = params[:download].present? ? "attachment" : "inline"
    png = ShortUrlQrCode.png(shortened_url(url.shortened), size: size)
    filename = ShortUrlQrCode.filename(url, format: :png, size: size)
    send_data png, type: "image/png", disposition: disposition, filename: filename
  end

  def send_qr_svg(url)
    disposition = params[:download].present? ? "attachment" : "inline"
    svg = ShortUrlQrCode.svg(shortened_url(url.shortened))
    send_data svg, type: "image/svg+xml", disposition: disposition, filename: ShortUrlQrCode.filename(url, format: :svg)
  end

  # The text goes back into the form, so an upload is turned into UTF-8 here.
  def bulk_input
    return params[:csv_text] unless params[:csv_file].respond_to?(:read)

    params[:csv_file].read(BulkUrlImporter::MAX_CSV_BYTES + 1)
  end

  def shortcode_unavailable_payload(message)
    status = if message.include?("already in use")
               "taken"
             elsif message.include?("conflicts with a valid site URL")
               "reserved"
             else
               "invalid"
             end
    {available: false, status: status, message: message}
  end
end
