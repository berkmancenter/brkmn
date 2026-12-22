# frozen_string_literal: true

# The redirect page is off by default: short links redirect at once until a
# superadmin sets a countdown in Site settings.
class ChangeRedirectCountdownSecondsDefaultToZero < ActiveRecord::Migration[8.1]
  def up
    change_column_default :app_settings, :redirect_countdown_seconds, from: 10, to: 0
    # The setting is one day old and in no release, so 10 is only its first
    # default, not a countdown somebody chose
    execute "UPDATE app_settings SET redirect_countdown_seconds = 0 WHERE redirect_countdown_seconds = 10"
  end

  def down
    change_column_default :app_settings, :redirect_countdown_seconds, from: 0, to: 10
  end
end
