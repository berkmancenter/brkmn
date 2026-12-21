# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_21_162853) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "api_tokens", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", limit: 100, null: false
    t.text "note"
    t.integer "access_level", default: 0, null: false
    t.string "token_digest"
    t.string "token_prefix", limit: 20
    t.integer "lifetime_days"
    t.datetime "expires_at"
    t.datetime "last_used_at"
    t.string "claim_digest"
    t.datetime "claim_expires_at"
    t.datetime "claimed_at"
    t.bigint "created_by_id"
    t.datetime "revoked_at"
    t.bigint "revoked_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["claim_digest"], name: "index_api_tokens_on_claim_digest", unique: true
    t.index ["created_by_id"], name: "index_api_tokens_on_created_by_id"
    t.index ["expires_at"], name: "index_api_tokens_on_expires_at"
    t.index ["revoked_at"], name: "index_api_tokens_on_revoked_at"
    t.index ["revoked_by_id"], name: "index_api_tokens_on_revoked_by_id"
    t.index ["token_digest"], name: "index_api_tokens_on_token_digest", unique: true
    t.index ["user_id"], name: "index_api_tokens_on_user_id"
    t.check_constraint "access_level = ANY (ARRAY[0, 1])", name: "api_tokens_access_level"
    t.check_constraint "lifetime_days IS NULL OR lifetime_days > 0", name: "api_tokens_lifetime_days_positive"
  end

  create_table "app_settings", force: :cascade do |t|
    t.integer "singleton_guard", default: 0, null: false
    t.text "reserved_shortcodes", default: "", null: false
    t.text "blocked_domains", default: "", null: false
    t.text "allowed_domains", default: "", null: false
    t.boolean "case_insensitive_shortcodes", default: true, null: false
    t.boolean "filter_bot_clicks", default: true, null: false
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "footer_text", default: "Berkman Klein Center for Internet & Society", null: false
    t.boolean "show_brand_image", default: true, null: false
    t.integer "redirect_countdown_seconds", default: 10, null: false
    t.index ["singleton_guard"], name: "index_app_settings_on_singleton_guard", unique: true
    t.index ["updated_by_id"], name: "index_app_settings_on_updated_by_id"
    t.check_constraint "singleton_guard = 0", name: "app_settings_singleton_guard"
  end

  create_table "sessions", force: :cascade do |t|
    t.string "session_id", null: false
    t.text "data"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["session_id"], name: "index_sessions_on_session_id", unique: true
    t.index ["updated_at"], name: "index_sessions_on_updated_at"
  end

  create_table "tags", force: :cascade do |t|
    t.string "name", limit: 50, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "url_access_requests", force: :cascade do |t|
    t.bigint "url_id", null: false
    t.bigint "user_id", null: false
    t.integer "status", default: 0, null: false
    t.bigint "resolved_by_id"
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["resolved_by_id"], name: "index_url_access_requests_on_resolved_by_id"
    t.index ["url_id", "user_id"], name: "index_url_access_requests_on_url_id_and_user_id", unique: true
    t.index ["url_id"], name: "index_url_access_requests_on_url_id"
    t.index ["user_id"], name: "index_url_access_requests_on_user_id"
    t.check_constraint "status = ANY (ARRAY[0, 1, 2])", name: "url_access_requests_status"
  end

  create_table "url_collaborators", force: :cascade do |t|
    t.bigint "url_id", null: false
    t.bigint "user_id", null: false
    t.bigint "granted_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["granted_by_id"], name: "index_url_collaborators_on_granted_by_id"
    t.index ["url_id", "user_id"], name: "index_url_collaborators_on_url_id_and_user_id", unique: true
    t.index ["url_id"], name: "index_url_collaborators_on_url_id"
    t.index ["user_id"], name: "index_url_collaborators_on_user_id"
  end

  create_table "url_daily_clicks", force: :cascade do |t|
    t.bigint "url_id", null: false
    t.date "clicked_on", null: false
    t.integer "clicks", default: 0, null: false
    t.integer "bot_clicks", default: 0, null: false
    t.index ["url_id", "clicked_on"], name: "index_url_daily_clicks_on_url_id_and_clicked_on", unique: true
    t.index ["url_id"], name: "index_url_daily_clicks_on_url_id"
  end

  create_table "url_referrer_clicks", force: :cascade do |t|
    t.bigint "url_id", null: false
    t.string "referrer_domain", limit: 255, null: false
    t.integer "clicks", default: 0, null: false
    t.index ["url_id", "referrer_domain"], name: "index_url_referrer_clicks_on_url_id_and_referrer_domain", unique: true
    t.index ["url_id"], name: "index_url_referrer_clicks_on_url_id"
  end

  create_table "url_revisions", force: :cascade do |t|
    t.bigint "url_id", null: false
    t.string "previous_to", limit: 10240, null: false
    t.string "new_to", limit: 10240, null: false
    t.bigint "edited_by_id"
    t.datetime "created_at", null: false
    t.index ["edited_by_id"], name: "index_url_revisions_on_edited_by_id"
    t.index ["url_id", "created_at"], name: "index_url_revisions_on_url_id_and_created_at"
    t.index ["url_id"], name: "index_url_revisions_on_url_id"
  end

  create_table "url_tags", force: :cascade do |t|
    t.bigint "url_id", null: false
    t.bigint "tag_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tag_id"], name: "index_url_tags_on_tag_id"
    t.index ["url_id", "tag_id"], name: "index_url_tags_on_url_id_and_tag_id", unique: true
    t.index ["url_id"], name: "index_url_tags_on_url_id"
  end

  create_table "urls", id: :serial, force: :cascade do |t|
    t.string "shortened", limit: 255
    t.string "to", limit: 10240, null: false
    t.integer "user_id"
    t.boolean "auto", default: true
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.integer "clicks", default: 0
    t.bigint "last_edited_by_id"
    t.datetime "last_edited_at"
    t.string "title", limit: 255
    t.text "note"
    t.datetime "last_clicked_at"
    t.integer "bot_clicks", default: 0, null: false
    t.index "lower((shortened)::text)", name: "index_urls_on_lower_shortened"
    t.index ["auto"], name: "index_urls_on_auto"
    t.index ["clicks"], name: "index_urls_on_clicks"
    t.index ["last_clicked_at"], name: "index_urls_on_last_clicked_at"
    t.index ["last_edited_by_id"], name: "index_urls_on_last_edited_by_id"
    t.index ["shortened"], name: "index_urls_on_shortened", unique: true
    t.index ["to"], name: "index_urls_on_to"
    t.index ["user_id"], name: "index_urls_on_user_id"
  end

  create_table "users", id: :serial, force: :cascade do |t|
    t.string "username", limit: 100, null: false
    t.string "email", limit: 100
    t.boolean "superadmin", default: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "encrypted_password", default: "", null: false
    t.datetime "remember_created_at", precision: nil
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "confirmation_sent_at"
    t.string "unconfirmed_email"
    t.boolean "api_only", default: false, null: false
    t.integer "failed_attempts", default: 0, null: false
    t.string "unlock_token"
    t.datetime "locked_at"
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.index "lower((email)::text)", name: "index_users_on_lower_email_unique", unique: true, where: "((email IS NOT NULL) AND ((email)::text <> ''::text))"
    t.index ["email"], name: "index_users_on_email"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["superadmin"], name: "index_users_on_superadmin"
    t.index ["unlock_token"], name: "index_users_on_unlock_token", unique: true
    t.index ["username"], name: "index_users_on_username_unique", unique: true
  end

  add_foreign_key "api_tokens", "users"
  add_foreign_key "api_tokens", "users", column: "created_by_id"
  add_foreign_key "api_tokens", "users", column: "revoked_by_id"
  add_foreign_key "app_settings", "users", column: "updated_by_id"
  add_foreign_key "url_access_requests", "urls"
  add_foreign_key "url_access_requests", "users"
  add_foreign_key "url_access_requests", "users", column: "resolved_by_id"
  add_foreign_key "url_collaborators", "urls"
  add_foreign_key "url_collaborators", "users"
  add_foreign_key "url_collaborators", "users", column: "granted_by_id"
  add_foreign_key "url_daily_clicks", "urls"
  add_foreign_key "url_referrer_clicks", "urls"
  add_foreign_key "url_revisions", "urls"
  add_foreign_key "url_revisions", "users", column: "edited_by_id"
  add_foreign_key "url_tags", "tags"
  add_foreign_key "url_tags", "urls"
  add_foreign_key "urls", "users", column: "last_edited_by_id"
end
