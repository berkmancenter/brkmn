# frozen_string_literal: true

class AddFooterTextAndShowBrandImageToAppSettings < ActiveRecord::Migration[8.1]
  DEFAULT_FOOTER_TEXT = "Berkman Klein Center for Internet & Society"

  def change
    change_table :app_settings, bulk: true do |t|
      t.text :footer_text, null: false, default: DEFAULT_FOOTER_TEXT
      t.boolean :show_brand_image, null: false, default: true
    end

    # The footer came from FOOTER_TEXT before: an installation that set it keeps its text.
    up_only do
      footer_text = ENV["FOOTER_TEXT"]
      execute("UPDATE app_settings SET footer_text = #{connection.quote(footer_text.strip)}") unless footer_text.nil?
    end
  end
end
