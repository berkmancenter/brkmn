# frozen_string_literal: true

class CreateUrlRevisions < ActiveRecord::Migration[8.1]
  def change
    create_table :url_revisions do |t|
      t.references :url, null: false, foreign_key: true
      t.string :previous_to, null: false, limit: 10_240
      t.string :new_to, null: false, limit: 10_240
      t.references :edited_by, foreign_key: {to_table: :users}
      t.datetime :created_at, null: false
    end

    add_index :url_revisions, [:url_id, :created_at]
  end
end
