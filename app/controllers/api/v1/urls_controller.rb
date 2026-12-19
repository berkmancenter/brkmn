# frozen_string_literal: true

module Api
  module V1
    # CRUD, bulk import, QR codes, and analytics for short URLs. Permissions
    # come from Ability, the same rules the web UI uses.
    class UrlsController < BaseController
      include Api::V1::UrlSerialization

      wrap_parameters :url, include: %i[to shortened title note tags]

      SCOPES = %w[mine all].freeze
      PRELOADS = [:user, :last_edited_by, :url_collaborators, :tags].freeze
      DEFAULT_STATS_DAYS = 30
      MAX_STATS_DAYS = 365

      before_action :require_write_access!, only: %i[create update destroy bulk]
      before_action :load_url, only: %i[show update destroy qr stats]

      # GET /api/v1/urls?scope=mine|all&search=&shortened=&tag=&clicks=&code_type=&ownership=&page=&per_page=
      def index
        return unless valid_index_params?

        urls = scoped_urls
        urls = urls.where(shortened: params[:shortened]) if params[:shortened].present?
        urls = urls.apply_filters(index_filters)
        urls = paginate(urls.includes(*PRELOADS).order(id: :desc))

        render json: {urls: urls.map { |url| serialize_url(url) }, meta: pagination_meta(urls)}
      end

      def show
        authorize! :read, @url
        render json: {url: serialize_url(@url)}
      end

      def create
        @url = Url.new(url_attributes_for_save.merge(user: current_user))

        if save_url
          render json: {url: serialize_url(@url)}, status: :created, location: api_v1_url_url(@url)
        else
          render_validation_errors(@url.errors)
        end
      end

      def bulk
        items = params[:urls]
        unless items.is_a?(Array) && items.any?
          return render_error(:bad_request, "bad_request", "urls must be a non-empty array of URL objects.")
        end

        result = BulkUrlImporter.import_items(items, user: current_user)
        unless result.valid?
          return render_error(
            :unprocessable_content,
            "validation_failed",
            result.error,
            details: {urls: [result.error]}
          )
        end

        render json: {
          results: result.items.map { |item| serialize_bulk_item(item) },
          meta: {total: result.total_count, created: result.created_count, failed: result.failed_count}
        }
      end

      # Only destination and metadata can change, as in the web UI.
      def update
        authorize! :update, @url
        attributes = url_params

        if attributes[:shortened].present? && attributes[:shortened] != @url.shortened
          @url.errors.add(:shortened, "can't be changed")
          return render_validation_errors(@url.errors)
        end

        if @url.update_with_editor(url_attributes_for_save(attributes).except(:shortened), editor: current_user)
          render json: {url: serialize_url(@url)}
        else
          render_validation_errors(@url.errors)
        end
      end

      def destroy
        authorize! :destroy, @url
        @url.destroy!
        head :no_content
      end

      def qr
        authorize! :read, @url
        short_link = shortened_url(@url.shortened)

        if svg_requested?
          send_data ShortUrlQrCode.svg(short_link),
            type: "image/svg+xml",
            disposition: "inline",
            filename: ShortUrlQrCode.filename(@url, format: :svg)
        else
          size = ShortUrlQrCode.normalize_size(params[:size])
          send_data ShortUrlQrCode.png(short_link, size: size),
            type: "image/png",
            disposition: "inline",
            filename: ShortUrlQrCode.filename(@url, format: :png, size: size)
        end
      end

      def stats
        authorize! :read, @url
        days = (Integer(params[:days], exception: false) || DEFAULT_STATS_DAYS).clamp(1, MAX_STATS_DAYS)
        series = @url.daily_click_series(days: days)
        referrers = @url.url_referrer_clicks.top(20).map { |r| {domain: r.referrer_domain, clicks: r.clicks} }

        render json: {
          stats: {
            url_id: @url.id,
            shortened: @url.shortened,
            clicks: @url.clicks || 0,
            bot_clicks: @url.bot_clicks || 0,
            last_clicked_at: @url.last_clicked_at,
            days: days,
            daily_clicks: series.map { |d| {date: d[:date].iso8601, clicks: d[:clicks], bot_clicks: d[:bot_clicks]} },
            referrers: referrers
          }
        }
      end

      private

      def valid_index_params?
        checks = [
          [:scope, params.fetch(:scope, "mine"), SCOPES],
          [:clicks, params[:clicks], UrlFiltering::CLICKS_FILTERS],
          [:code_type, params[:code_type], UrlFiltering::CODE_TYPES],
          [:ownership, params[:ownership], UrlFiltering::OWNERSHIP_FILTERS]
        ]

        checks.each do |name, value, allowed|
          next if value.blank? || allowed.include?(value)

          render_error(:bad_request, "bad_request", "#{name} must be one of: #{allowed.join(", ")}.")
          return false
        end
        true
      end

      def scoped_urls
        case params[:ownership]
        when "owned" then Url.owned_by_user(current_user)
        when "shared" then Url.shared_with_user(current_user)
        when "orphaned" then Url.orphaned
        else params.fetch(:scope, "mine") == "all" ? Url.all : Url.mine(current_user)
        end
      end

      def index_filters
        {
          search: params[:search].presence,
          tag: params[:tag].presence,
          clicks: params[:clicks].presence,
          code_type: params[:code_type].presence
        }
      end

      def save_url
        @url.save
      rescue ActiveRecord::RecordNotUnique
        @url.errors.add(:shortened, "(#{@url.shortened}) is already in use. Please choose another.")
        false
      end

      def load_url
        @url = Url.includes(*PRELOADS).find(params[:id])
      end

      def url_params
        nested = params.require(:url)
        raise ActionController::ParameterMissing, :url unless nested.is_a?(ActionController::Parameters)

        permitted = nested.permit(:to, :shortened, :title, :note)
        if nested.key?(:tags)
          permitted[:tags] = nested[:tags].is_a?(Array) ? nested[:tags].map(&:to_s) : nested[:tags].to_s
        end
        permitted
      end

      def url_attributes_for_save(attributes = url_params)
        hash = attributes.to_h.symbolize_keys
        if hash.key?(:tags)
          tags_value = hash.delete(:tags)
          if tags_value.is_a?(Array)
            hash[:tag_names] = tags_value
          else
            hash[:tag_list] = tags_value.to_s
          end
        end
        hash
      end

      def svg_requested?
        params[:format].to_s.downcase == "svg" || request.headers["Accept"].to_s.include?("image/svg+xml")
      end

      def serialize_bulk_item(item)
        if item.created?
          {row: item.row, status: "created", url: serialize_url(item.url)}
        else
          {row: item.row, status: "error", errors: item.errors}
        end
      end
    end
  end
end
