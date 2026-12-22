# frozen_string_literal: true

# The user manual (docs/user-manual.md), shown in the app by Help in the header.
# The file is written for GitHub and stays the only copy of the manual. The
# headings get the same anchors as on GitHub (#7-bulk-csv-import), so links to
# them work in both places. Pictures come from docs/images, links to the other
# documents of docs (API documentation) open them on GitHub.
class UserManual
  DIRECTORY = Rails.root.join("docs")
  FILE_NAME = "user-manual.md"
  IMAGE_DIRECTORY = DIRECTORY.join("images")
  IMAGE_PATTERN = "**/*.{png,jpg,jpeg,gif,webp}"
  GITHUB_DOCS_URL = "https://github.com/berkmancenter/brkmn/blob/main/docs/"

  # GitHub's Markdown. Raw HTML is left out (comrak's default), the manual has none.
  MARKDOWN = Commonmarker.new(
    options: {
      extension: {strikethrough: true, table: true, autolink: true, header_ids: ""},
      render: {gfm_quirks: true}
    }
  )
  # The page shows only these, with the sanitize helper
  ALLOWED_TAGS = %w[
    h2 h3 h4 h5 h6 p br hr a img strong em del code pre kbd blockquote ul ol li table thead tbody tr th td
  ].freeze
  ALLOWED_ATTRIBUTES = %w[id href src alt title loading].freeze

  # title: the text of the first heading, the title of the page.
  # html: everything below it, to sanitize with ALLOWED_TAGS and ALLOWED_ATTRIBUTES.
  attr_reader :title, :html

  # Only files found below the image folder are served, so a path with ".."
  # never reaches other files.
  def self.image_file(relative_path)
    IMAGE_DIRECTORY.glob(IMAGE_PATTERN).find { |file| file.relative_path_from(IMAGE_DIRECTORY).to_s == relative_path }
  end

  # image_path builds the address of a picture below docs/images.
  def initialize(image_path:, markdown: DIRECTORY.join(FILE_NAME).read)
    @image_path = image_path
    fragment = Nokogiri::HTML5.fragment(MARKDOWN.to_html(markdown))
    @title = fragment.at_css("h1")&.remove&.text
    @html = finish(fragment)
  end

  private

  def finish(fragment)
    # The empty links that comrak adds to the headings
    fragment.css("a.anchor").each(&:remove)
    fragment.css("a[href]").each { |link| point_link(link) }
    fragment.css("img[src]").each { |image| point_image(image) }
    fragment.to_html
  end

  # Links within the page and to other websites stay, links to other documents
  # of docs open them on GitHub.
  def point_link(link)
    uri = URI.parse(link["href"])
    return if uri.scheme || uri.path.blank?

    link["href"] = uri.path == FILE_NAME ? "##{uri.fragment}" : URI.join(GITHUB_DOCS_URL, link["href"]).to_s
  rescue URI::Error
    link.replace(link.children)
  end

  def point_image(image)
    path = image["src"].delete_prefix("images/")
    return unless image["src"].start_with?("images/") && self.class.image_file(path)

    image["src"] = @image_path.call(path)
    image["loading"] = "lazy"
  end
end
