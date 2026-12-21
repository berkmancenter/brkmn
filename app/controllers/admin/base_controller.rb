# frozen_string_literal: true

module Admin
  class BaseController < ApplicationController
    before_action :authenticate_user!
    before_action :require_superadmin!

    private

    def require_superadmin!
      return if current_user.superadmin?

      redirect_to urls_path, alert: "Only superadmins can access this page.", status: :see_other
    end
  end
end
