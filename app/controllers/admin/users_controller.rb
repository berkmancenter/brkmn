# frozen_string_literal: true

module Admin
  class UsersController < BaseController
    ROLES = %w[superadmin regular external].freeze
    STATUSES = %w[locked unconfirmed].freeze
    PER_PAGE = 50

    before_action :set_user, only: %i[toggle_superadmin unlock reassign_urls]

    def index
      @page_title = "Users - Settings - #{REDIRECT_DOMAIN}"
      @filters = params.permit(:q, :role, :status).to_h.symbolize_keys
      @users = filtered_users
        .order(superadmin: :desc, created_at: :desc, id: :desc)
        .paginate(page: params[:page], per_page: PER_PAGE)

      user_ids = @users.map(&:id)
      @url_counts = Url.where(user_id: user_ids).group(:user_id).count
      @token_counts = ApiToken.active.where(user_id: user_ids).group(:user_id).count
      @orphaned_urls = Url.orphaned.order(clicks: :desc, created_at: :desc).limit(50)
      @orphaned_count = Url.orphaned.count
    end

    def toggle_superadmin
      if @user == current_user
        return redirect_back_or_to admin_users_path,
          alert: "You cannot change your own superadmin role.",
          status: :see_other
      end

      if @user.api_only?
        return redirect_back_or_to admin_users_path,
          alert: "External API-only accounts cannot be granted superadmin privileges.",
          status: :see_other
      end

      role_change = toggle_superadmin_role
      if role_change == :last_superadmin
        return redirect_back_or_to admin_users_path,
          alert: "At least one superadmin account must remain.",
          status: :see_other
      end

      action = role_change == :granted ? "granted superadmin privileges to" : "removed superadmin privileges from"
      redirect_back_or_to admin_users_path,
        notice: "Successfully #{action} #{@user.email || @user.username}.",
        status: :see_other
    end

    def unlock
      unless @user.locked?
        return redirect_back_or_to admin_users_path,
          alert: "#{@user.email || @user.username} is not locked.",
          status: :see_other
      end

      @user.unlock_account!
      redirect_back_or_to admin_users_path,
        notice: "Account for #{@user.email || @user.username} was unlocked.",
        status: :see_other
    end

    def reassign_urls
      target = find_user_by_email(params[:target_email])
      if target.blank?
        return redirect_back_or_to admin_users_path,
          alert: "No user was found with email “#{params[:target_email]}”.",
          status: :see_other
      end

      if target == @user
        return redirect_back_or_to admin_users_path,
          alert: "Choose a different user to reassign links to.",
          status: :see_other
      end

      count = bulk_transfer_urls(Url.where(user_id: @user.id), to: target)
      source_label = @user.email || @user.username
      target_label = target.email || target.username
      redirect_back_or_to admin_users_path,
        notice: "Reassigned #{helpers.pluralize(count, "link")} from #{source_label} to #{target_label}.",
        status: :see_other
    end

    def reassign_orphaned_urls
      target = find_user_by_email(params[:target_email])
      if target.blank?
        return redirect_back_or_to admin_users_path,
          alert: "No user was found with email “#{params[:target_email]}”.",
          status: :see_other
      end

      scope = Url.orphaned
      selected_ids = Array(params[:url_ids]).filter_map { |id| Integer(id, exception: false) }
      scope = scope.where(id: selected_ids) if selected_ids.any?

      count = bulk_transfer_urls(scope, to: target)
      redirect_back_or_to admin_users_path,
        notice: "Assigned #{helpers.pluralize(count, "orphaned link")} to #{target.email || target.username}.",
        status: :see_other
    end

    private

    def set_user
      @user = User.find(params[:id])
    end

    def filtered_users
      users = User.all
      users = filter_by_role(users, @filters[:role])
      users = filter_by_status(users, @filters[:status])
      search_users(users, @filters[:q])
    end

    def filter_by_role(users, role)
      case role
      when "superadmin" then users.where(superadmin: true)
      when "regular" then users.where(superadmin: false, api_only: false)
      when "external" then users.where(api_only: true)
      else users
      end
    end

    def filter_by_status(users, status)
      case status
      when "locked" then users.where.not(locked_at: nil)
      when "unconfirmed" then users.where(api_only: false, confirmed_at: nil)
      else users
      end
    end

    def search_users(users, query)
      return users if query.blank?

      pattern = "%#{ActiveRecord::Base.sanitize_sql_like(query.strip.downcase)}%"
      users.where("LOWER(email) LIKE :pattern OR LOWER(username) LIKE :pattern", pattern: pattern)
    end

    def find_user_by_email(email)
      User.lookup_by_email(email)
    end

    # Lock every current superadmin in a consistent order, so two admins can't
    # demote each other at the same time and leave the site without an admin.
    def toggle_superadmin_role
      User.transaction do
        User.where(superadmin: true).order(:id).lock.load
        @user.reload
        if @user.superadmin? && User.where(superadmin: true).count <= 1
          :last_superadmin
        else
          @user.update!(superadmin: !@user.superadmin?)
          @user.superadmin? ? :granted : :removed
        end
      end
    end

    def bulk_transfer_urls(scope, to:)
      url_ids = scope.pluck(:id)
      return 0 if url_ids.empty?

      ActiveRecord::Base.transaction do
        UrlCollaborator.where(url_id: url_ids, user_id: to.id).delete_all
        # The new owner's own pending requests are answered by the transfer,
        # like in Url#transfer_ownership_to!.
        UrlAccessRequest.pending.where(url_id: url_ids, user_id: to.id).update_all(
          status: UrlAccessRequest.statuses[:approved],
          resolved_by_id: current_user.id,
          resolved_at: Time.current,
          updated_at: Time.current
        )
        Url.where(id: url_ids).update_all(user_id: to.id, updated_at: Time.current)
      end
      url_ids.size
    end
  end
end
