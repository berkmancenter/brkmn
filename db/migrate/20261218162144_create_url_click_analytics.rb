# frozen_string_literal: true

class CreateUrlClickAnalytics < ActiveRecord::Migration[8.1]
  def change
    create_table :url_daily_clicks do |t|
      t.references :url, null: false, foreign_key: true
      t.date :clicked_on, null: false
      t.integer :clicks, null: false, default: 0
      t.integer :bot_clicks, null: false, default: 0
    end

    add_index :url_daily_clicks, [:url_id, :clicked_on], unique: true

    create_table :url_referrer_clicks do |t|
      t.references :url, null: false, foreign_key: true
      t.string :referrer_domain, null: false, limit: 255
      t.integer :clicks, null: false, default: 0
    end

    add_index :url_referrer_clicks, [:url_id, :referrer_domain], unique: true
  end
end
