# frozen_string_literal: true

class CreateAppSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :app_settings do |t|
      t.integer :singleton_guard, null: false, default: 0
      t.text :reserved_shortcodes, null: false, default: ""
      t.text :blocked_domains, null: false, default: ""
      t.text :allowed_domains, null: false, default: ""
      t.boolean :case_insensitive_shortcodes, null: false, default: false
      t.boolean :filter_bot_clicks, null: false, default: true
      t.references :updated_by, foreign_key: {to_table: :users}
      t.timestamps
    end

    add_index :app_settings, :singleton_guard, unique: true
    add_check_constraint :app_settings, "singleton_guard = 0", name: "app_settings_singleton_guard"
  end
end
