# frozen_string_literal: true

class EnforceUniqueUserIdentities < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    add_index :users,
      "LOWER(email)",
      unique: true,
      where: "email IS NOT NULL AND email <> ''",
      name: "index_users_on_lower_email_unique",
      algorithm: :concurrently
    add_index :users,
      :username,
      unique: true,
      name: "index_users_on_username_unique",
      algorithm: :concurrently
    remove_index :users, name: "index_users_on_username", algorithm: :concurrently
  end

  def down
    add_index :users, :username, name: "index_users_on_username", algorithm: :concurrently
    remove_index :users, name: "index_users_on_username_unique", algorithm: :concurrently
    remove_index :users, name: "index_users_on_lower_email_unique", algorithm: :concurrently
  end
end
