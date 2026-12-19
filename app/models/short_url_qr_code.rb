# frozen_string_literal: true

# Renders QR codes (PNG at configurable size, or crisp SVG) for a short URL.
# Shared by the web UI and the JSON API.
module ShortUrlQrCode
  DEFAULT_SIZE = 400
  MIN_SIZE = 100
  MAX_SIZE = 2000
  PRESET_SIZES = [200, 400, 800, 1200].freeze

  PNG_OPTIONS = {
    bit_depth: 1,
    border_modules: 1,
    color_mode: ChunkyPNG::COLOR_GRAYSCALE,
    color: "black",
    file: nil,
    fill: "white",
    module_px_size: 6,
    resize_exactly_to: false,
    resize_gte_to: false,
    size: DEFAULT_SIZE
  }.freeze

  SVG_OPTIONS = {
    color: "000000",
    fill: "ffffff",
    module_size: 6,
    offset: 12,
    shape_rendering: "crispEdges",
    standalone: true,
    use_path: true,
    viewbox: true
  }.freeze

  def self.normalize_size(value)
    parsed = Integer(value, exception: false)
    return DEFAULT_SIZE if parsed.nil?

    parsed.clamp(MIN_SIZE, MAX_SIZE)
  end

  def self.png(short_url, size: DEFAULT_SIZE)
    normalized_size = normalize_size(size)
    options = PNG_OPTIONS.merge(size: normalized_size)
    options = options.merge(resize_exactly_to: normalized_size) if normalized_size != DEFAULT_SIZE
    RQRCode::QRCode.new(short_url).as_png(options)
  end

  def self.svg(short_url)
    RQRCode::QRCode.new(short_url).as_svg(SVG_OPTIONS)
  end

  def self.filename(url, format: :png, size: nil)
    ext = format.to_sym == :svg ? "svg" : "png"
    size_suffix = ext == "png" && size.present? && size.to_i != DEFAULT_SIZE ? "-#{normalize_size(size)}px" : ""
    "brkmn-qr-#{url.shortened}#{size_suffix}.#{ext}"
  end
end
