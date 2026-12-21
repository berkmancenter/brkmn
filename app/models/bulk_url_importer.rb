# frozen_string_literal: true

require "csv"

# Creates a batch of short URLs from CSV text/uploads or API payloads.
# Each row is validated independently so valid entries still succeed.
class BulkUrlImporter
  MAX_ITEMS = 200
  MAX_CSV_BYTES = 5.megabytes
  DESTINATION_HEADERS = %w[to url destination].freeze
  HEADER_KEYS = %w[to url destination shortened code title note tags].freeze

  ItemResult = Data.define(:row, :status, :input, :url, :errors) do
    def created?
      status == :created
    end
  end

  Result = Data.define(:items, :error) do
    def valid?
      error.blank?
    end

    def total_count
      items.size
    end

    def created_count
      items.count(&:created?)
    end

    def failed_count
      total_count - created_count
    end
  end

  def self.sample_csv
    <<~CSV
      to,shortened,title,note,tags
      https://example.org/conference-schedule,conf-2026,Conference Schedule,Main room agenda,"events, conference"
      https://example.org/feedback-form,,Session Feedback,Post-talk survey,events
    CSV
  end

  # Uploads are read as binary (ASCII-8BIT): read the bytes as UTF-8 and only
  # drop invalid ones, plus the byte order mark spreadsheet apps add.
  def self.normalize_text(text)
    text.to_s.dup.force_encoding(Encoding::UTF_8).scrub("").delete_prefix("\uFEFF")
  end

  def self.import_csv(text, user:)
    new(user: user).import_csv(text)
  end

  def self.import_items(items, user:)
    new(user: user).import_items(items)
  end

  def initialize(user:)
    @user = user
  end

  def import_csv(text)
    raw_content = text.to_s
    if raw_content.bytesize > MAX_CSV_BYTES
      return Result.new(items: [], error: "CSV input must not exceed #{MAX_CSV_BYTES / 1.megabyte} MB.")
    end

    content = self.class.normalize_text(raw_content).strip
    return Result.new(items: [], error: "Provide at least one URL to import.") if content.blank?

    rows = parse_csv_rows(content)
    return Result.new(items: [], error: "Provide at least one URL to import.") if rows.empty?

    import_items(rows)
  rescue CSV::MalformedCSVError => e
    Result.new(items: [], error: "Could not read CSV: #{e.message}")
  end

  def import_items(items)
    unless items.is_a?(Array) && items.any?
      return Result.new(items: [], error: "Provide at least one URL to import.")
    end

    if items.size > MAX_ITEMS
      return Result.new(items: [], error: "At most #{MAX_ITEMS} URLs can be imported at once.")
    end

    results = items.each_with_index.map { |entry, index| import_one(entry, index + 1) }
    Result.new(items: results, error: nil)
  end

  private

  def parse_csv_rows(content)
    raw_rows = limited_csv_rows(content)
    return [] if raw_rows.empty?
    return map_positional_rows(raw_rows) unless header_row?(raw_rows.first)

    headers = raw_rows.shift.map { |cell| cell.to_s.strip.downcase }
    raw_rows.map { |row| map_header_row(headers, row) }
  end

  def limited_csv_rows(content)
    raw_rows = []
    header_rows = nil
    CSV.parse(content, skip_blanks: true) do |row|
      next if row.all?(&:blank?)

      raw_rows << row
      header_rows ||= header_row?(row) ? 1 : 0
      break if raw_rows.size > MAX_ITEMS + header_rows
    end
    raw_rows
  end

  def map_positional_rows(rows)
    rows.map { |row| map_positional_row(row) }
  end

  def header_row?(row)
    normalized = row.map { |cell| cell.to_s.strip.downcase }
    normalized.intersect?(DESTINATION_HEADERS) && (normalized - [""]).all? { |cell| HEADER_KEYS.include?(cell) }
  end

  def map_header_row(headers, row)
    mapped = {}
    headers.each_with_index do |header, index|
      mapped[header] = row[index]&.strip
    end

    {
      to: mapped["to"] || mapped["url"] || mapped["destination"],
      shortened: mapped["shortened"] || mapped["code"],
      title: mapped["title"],
      note: mapped["note"],
      tags: mapped["tags"]
    }
  end

  def map_positional_row(row)
    {
      to: row[0]&.strip,
      shortened: row[1]&.strip,
      title: row[2]&.strip,
      note: row[3]&.strip,
      tags: row[4]&.strip
    }
  end

  def import_one(entry, row_number)
    attributes = normalize_entry(entry)
    unless attributes
      return ItemResult.new(
        row: row_number, status: :error, input: {}, url: nil, errors: {base: ["must be an object"]}
      )
    end

    url = build_url(attributes)
    if save_url(url)
      ItemResult.new(row: row_number, status: :created, input: attributes, url: url, errors: {})
    else
      ItemResult.new(row: row_number, status: :error, input: attributes, url: url, errors: url.errors.to_hash)
    end
  end

  def normalize_entry(entry)
    return nil unless entry.is_a?(Hash) || entry.is_a?(ActionController::Parameters)

    {
      to: fetch_entry_value(entry, :to),
      shortened: fetch_entry_value(entry, :shortened),
      title: fetch_entry_value(entry, :title),
      note: fetch_entry_value(entry, :note),
      tags: fetch_entry_value(entry, :tags)
    }
  end

  def fetch_entry_value(entry, key)
    entry.key?(key) ? entry[key] : entry[key.to_s]
  end

  def build_url(attributes)
    url = Url.new(
      to: attributes[:to],
      shortened: attributes[:shortened],
      title: attributes[:title],
      note: attributes[:note],
      user: @user
    )
    if attributes[:tags].is_a?(Array)
      url.tag_names = attributes[:tags]
    elsif attributes[:tags].present?
      url.tag_list = attributes[:tags]
    end
    url
  end

  def save_url(url)
    url.save
  rescue ActiveRecord::RecordNotUnique
    url.errors.add(:shortened, "(#{url.shortened}) is already in use. Please choose another.")
    false
  end
end
