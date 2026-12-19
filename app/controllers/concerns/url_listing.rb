# frozen_string_literal: true

module UrlListing
  extend ActiveSupport::Concern

  PER_PAGE_LIMIT = 100
  ALLOWED_SORT_COLUMNS = ["shortened", '"to"', "clicks", "created_at", "last_clicked_at"].freeze
  FILTER_KEYS = %i[search tag clicks code_type ownership].freeze

  included do
    helper_method :sort_column, :sort_direction, :active_filters, :any_filters_active?
  end

  private

  def active_filters
    @active_filters ||= {
      search: url_params[:search].to_s.strip.presence,
      tag: Tag.normalize(url_params[:tag]).presence,
      clicks: UrlFiltering::CLICKS_FILTERS.include?(url_params[:clicks]) ? url_params[:clicks] : nil,
      code_type: UrlFiltering::CODE_TYPES.include?(url_params[:code_type]) ? url_params[:code_type] : nil,
      ownership: UrlFiltering::OWNERSHIP_FILTERS.include?(url_params[:ownership]) ? url_params[:ownership] : nil
    }.compact
  end

  def any_filters_active?
    active_filters.except(:search).any?
  end

  def load_url_lists
    @available_tags = Tag.alphabetical.pluck(:name)
    my_scope = my_urls_scope
    others_scope = not_my_urls_scope
    @my_urls = my_scope && organized(my_scope.apply_filters(active_filters), :my_page)
    @not_my_urls = others_scope && organized(others_scope.apply_filters(active_filters), :others_page)
  end

  # The first list ("My URLs", "Owned by me", "Shared with me"), nil when
  # the ownership filter hides it.
  def my_urls_scope
    case active_filters[:ownership]
    when "owned" then Url.owned_by_user(current_user)
    when "shared" then Url.shared_with_user(current_user)
    when "orphaned" then nil
    else Url.mine(current_user)
    end
  end

  def not_my_urls_scope
    case active_filters[:ownership]
    when "owned", "shared" then nil
    when "orphaned" then Url.orphaned
    else Url.not_mine(current_user)
    end
  end

  def url_params
    params.permit(
      :id,
      :search,
      :tag,
      :clicks,
      :code_type,
      :ownership,
      :my_page,
      :others_page,
      :per_page,
      :sort,
      :direction
    )
  end

  def per_page
    value = url_params[:per_page].to_i
    [value, self.class::PER_PAGE_LIMIT].min if value.positive?
  end

  def sort_column
    sort = url_params[:sort] || session[:sort]
    session[:sort] = sort if url_params[:sort] != session[:sort]
    ALLOWED_SORT_COLUMNS.include?(sort) ? sort : "shortened"
  end

  def sort_direction
    direction = url_params[:direction] || session[:direction]
    session[:direction] = direction if url_params[:direction] != session[:direction]
    %w[asc desc].include?(direction) ? direction : "asc"
  end

  def organized(relation, page_indicator)
    order_clause = if sort_column == "last_clicked_at"
                     "last_clicked_at #{sort_direction} NULLS LAST"
                   else
                     "#{sort_column} #{sort_direction}"
                   end

    relation.with_sharing_details
      .order(Arel.sql(order_clause))
      .paginate(page: url_params[page_indicator], per_page: per_page)
  end

  def hilite
    current = sort_column
    @shortened_header = current == "shortened" ? "shortened hilite" : "shortened"
    @to_header = current == '"to"' ? "to hilite" : "to"
    @created_header = current == "created_at" ? "created_at hilite" : "created_at"
    @clicks_header = current == "clicks" ? "clicks hilite" : "clicks"
    @last_clicked_header = current == "last_clicked_at" ? "last_clicked_at hilite" : "last_clicked_at"
  end
end
