# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserManual do
  def manual(markdown = nil)
    options = {image_path: ->(path) { "/help/images/#{path}" }}
    options[:markdown] = markdown if markdown
    described_class.new(**options)
  end

  def html(markdown = nil)
    Nokogiri::HTML5.fragment(manual(markdown).html)
  end

  describe "#title and #html" do
    it "takes the first heading as the title and leaves it out of the text" do
      user_manual = manual("# brkmn User Manual\n\nIntro\n")

      expect(user_manual.title).to eq("brkmn User Manual")
      expect(Nokogiri::HTML5.fragment(user_manual.html).text.strip).to eq("Intro")
    end

    it "joins the lines of a paragraph, like GitHub" do
      text = html("A long sentence that\ngoes on in the next line.\n")

      expect(text.css("br")).to be_empty
      expect(text.at_css("p").text.squish).to eq("A long sentence that goes on in the next line.")
    end

    it "gives the headings the same anchors as GitHub, without empty links" do
      markdown = "# Title\n\n## 1. Getting started & creating links\n\n### Delegating edit access\n\n" \
                 "## Contents\n\n## Contents\n"
      text = html(markdown)

      expect(text.css("h2, h3").map { |heading| [heading.name, heading["id"], heading.text] }).to eq(
        [
          ["h2", "1-getting-started--creating-links", "1. Getting started & creating links"],
          ["h3", "delegating-edit-access", "Delegating edit access"],
          ["h2", "contents", "Contents"],
          ["h2", "contents-1", "Contents"]
        ]
      )
      expect(text.css("a")).to be_empty
    end

    it "keeps links within the page and to other websites" do
      text = html("[Up](#contents), [GitHub](https://github.com) and [mail](mailto:help@example.org)")

      expect(text.css("a").pluck("href")).to eq(["#contents", "https://github.com", "mailto:help@example.org"])
    end

    it "opens the other documents of docs on GitHub, with the anchor" do
      text = html("[API](api/README.md#quick-start), [OpenAPI](api/openapi.yaml) and [index](README.md)")

      expect(text.css("a").pluck("href")).to eq(
        [
          "https://github.com/berkmancenter/brkmn/blob/main/docs/api/README.md#quick-start",
          "https://github.com/berkmancenter/brkmn/blob/main/docs/api/openapi.yaml",
          "https://github.com/berkmancenter/brkmn/blob/main/docs/README.md"
        ]
      )
    end

    it "keeps links to the manual itself on the page" do
      expect(html("[QR codes](user-manual.md#4-qr-codes)").at_css("a")["href"]).to eq("#4-qr-codes")
    end

    it "shows the pictures of docs/images from the app, loaded when they are scrolled to" do
      image = html("![Dashboard](images/01-dashboard-and-create.png)").at_css("img")

      expect(image["src"]).to eq("/help/images/01-dashboard-and-create.png")
      expect(image["alt"]).to eq("Dashboard")
      expect(image["loading"]).to eq("lazy")
    end

    it "leaves out raw HTML and dangerous links" do
      text = html("<script>alert(1)</script>\n\n<b onclick=\"alert(1)\">Hi</b> [x](javascript:alert(1))\n")

      expect(text.css("script, b, [onclick]")).to be_empty
      expect(text.css("a[href^='javascript']")).to be_empty
    end
  end

  # The real docs/user-manual.md
  describe "the user manual" do
    let(:text) { html }

    it "has a title" do
      expect(manual.title).to eq("brkmn User Manual")
    end

    it "links every entry of the contents to a heading of the page" do
      ids = text.css("[id]").pluck("id")
      anchors = text.css("a[href^='#']").map { |link| link["href"].delete_prefix("#") }

      expect(anchors).not_to be_empty
      expect(anchors - ids).to be_empty
    end

    it "shows only pictures that the app serves" do
      sources = text.css("img").pluck("src")

      expect(sources).not_to be_empty
      sources.each do |source|
        expect(source).to start_with("/help/images/")
        expect(described_class.image_file(source.delete_prefix("/help/images/"))).to be_present
      end
    end

    it "opens on GitHub only documents that are in docs" do
      github = text.css("a[href^='#{described_class::GITHUB_DOCS_URL}']").map do |link|
        URI.parse(link["href"]).path.delete_prefix(URI.parse(described_class::GITHUB_DOCS_URL).path)
      end

      expect(github).not_to be_empty
      github.each { |path| expect(described_class::DIRECTORY.join(path)).to be_file }
    end
  end

  describe ".image_file" do
    it "finds a picture below docs/images" do
      expect(described_class.image_file("01-dashboard-and-create.png"))
        .to eq(described_class::IMAGE_DIRECTORY.join("01-dashboard-and-create.png"))
    end

    it "finds no files outside docs/images" do
      [
        "../user-manual.md",
        "../../config/database.yml",
        "../images/../user-manual.md",
        described_class::IMAGE_DIRECTORY.join("01-dashboard-and-create.png").to_s,
        ""
      ].each do |path|
        expect(described_class.image_file(path)).to be_nil, "#{path.inspect} should not be served"
      end
    end
  end
end
