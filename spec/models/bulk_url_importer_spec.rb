# frozen_string_literal: true

require "rails_helper"

RSpec.describe BulkUrlImporter do
  let(:user) { create(:user) }

  it "imports CSV rows with headers, metadata, and tags while reporting invalid rows" do
    csv = <<~CSV
      to,shortened,title,note,tags
      https://example.org/one,batch-one,First Link,Main page,"events, spring-2026"
      https://example.org/two,,Second Link,,research
      https://ex ample.org,bad-one,Invalid,,
    CSV

    result = described_class.import_csv(csv, user: user)

    expect(result).to be_valid
    expect(result.total_count).to eq(3)
    expect(result.created_count).to eq(2)
    expect(result.failed_count).to eq(1)

    first = Url.find_by!(shortened: "batch-one")
    expect(first).to have_attributes(user: user, title: "First Link", note: "Main page")
    expect(first.tag_names).to eq(%w[events spring-2026])
    expect(result.items[2].errors[:to]).to include("must be a valid url")
  end

  it "keeps non-ASCII text of binary uploads and ignores the byte order mark" do
    csv = "\uFEFFto,shortened,title,note\nhttps://example.org/caf%C3%A9,utf8-row,Café,Zürich office\n".b

    result = described_class.import_csv(csv, user: user)

    expect(result.created_count).to eq(1)
    expect(result.failed_count).to eq(0)
    expect(Url.find_by!(shortened: "utf8-row")).to have_attributes(title: "Café", note: "Zürich office")
  end

  it "accepts headerless plain URLs" do
    csv = "https://example.org/plain-a\nhttps://example.org/plain-b,plain-b\n"
    result = described_class.import_csv(csv, user: user)

    expect(result).to be_valid
    expect(result.created_count).to eq(2)
    expect(Url.find_by!(shortened: "plain-b").to).to eq("https://example.org/plain-b")
  end

  it "rejects batches over MAX_ITEMS" do
    stub_const("BulkUrlImporter::MAX_ITEMS", 2)
    items = 3.times.map { |i| {to: "https://example.org/#{i}"} }

    result = described_class.import_items(items, user: user)
    expect(result).not_to be_valid
    expect(result.error).to include("At most 2 URLs")
  end

  it "stops parsing after enough rows to reject an oversized batch" do
    stub_const("BulkUrlImporter::MAX_ITEMS", 2)
    csv = <<~CSV
      https://example.org/1,one
      https://example.org/2,two
      https://example.org/3,three
      "malformed
    CSV

    result = described_class.import_csv(csv, user: user)

    expect(result).not_to be_valid
    expect(result.error).to eq("At most 2 URLs can be imported at once.")
  end

  it "rejects CSV input above the byte limit before parsing" do
    stub_const("BulkUrlImporter::MAX_CSV_BYTES", 20)

    result = described_class.import_csv("x" * 21, user: user)

    expect(result).not_to be_valid
    expect(result.error).to include("must not exceed")
  end
end
