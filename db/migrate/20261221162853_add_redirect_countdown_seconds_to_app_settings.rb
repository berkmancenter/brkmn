# frozen_string_literal: true

class AddRedirectCountdownSecondsToAppSettings < ActiveRecord::Migration[8.1]
  def change
    # Seconds the redirect page waits before it opens the destination, 0 redirects at once
    add_column :app_settings, :redirect_countdown_seconds, :integer, null: false, default: 10
  end
end
