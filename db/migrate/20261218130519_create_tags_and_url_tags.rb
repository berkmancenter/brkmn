# frozen_string_literal: true

class CreateTagsAndUrlTags < ActiveRecord::Migration[8.1]
  def change
    create_table :tags do |t|
      t.string :name, null: false, limit: 50
      t.timestamps
    end

    add_index :tags, :name, unique: true

    create_table :url_tags do |t|
      t.references :url, null: false, foreign_key: true
      t.references :tag, null: false, foreign_key: true
      t.timestamps
    end

    add_index :url_tags, [:url_id, :tag_id], unique: true
  end
end
