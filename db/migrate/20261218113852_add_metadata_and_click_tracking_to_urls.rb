# frozen_string_literal: true

class AddMetadataAndClickTrackingToUrls < ActiveRecord::Migration[8.1]
  def change
    change_table :urls do |t|
      t.string :title, limit: 255
      t.text :note
      t.datetime :last_clicked_at
      t.integer :bot_clicks, null: false, default: 0
    end

    add_index :urls, :last_clicked_at
    add_index :urls, "lower(shortened)", name: "index_urls_on_lower_shortened"
  end
end
