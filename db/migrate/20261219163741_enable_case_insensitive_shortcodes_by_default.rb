# frozen_string_literal: true

class EnableCaseInsensitiveShortcodesByDefault < ActiveRecord::Migration[8.1]
  def up
    change_column_default :app_settings, :case_insensitive_shortcodes, from: false, to: true

    # Settings no superadmin has saved yet still hold the old default. An
    # installation that turned it off with the env variable keeps it off.
    env_value = ENV["CASE_INSENSITIVE_SHORTCODES"]
    return if env_value.present? && !ActiveModel::Type::Boolean.new.cast(env_value)

    execute <<~SQL.squish
      UPDATE app_settings SET case_insensitive_shortcodes = TRUE WHERE updated_by_id IS NULL
    SQL
  end

  def down
    change_column_default :app_settings, :case_insensitive_shortcodes, from: true, to: false
  end
end
