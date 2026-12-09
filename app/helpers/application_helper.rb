module ApplicationHelper
  include Pagy::Frontend

  MARKDOWN_RENDERER = Commonmarker.new(
    options: {
      extension: { table: true, autolink: true, strikethrough: true, tasklist: true, shortcodes: true, header_ids: "" },
      render: { hardbreaks: true, github_pre_lang: true, escaped_char_spans: true }
    },
    plugins: { syntax_highlighter: { theme: "base16-ocean.dark" } }
  )

  def meta_title
    [@meta_title, 'Open Sustainable Technology'].compact.join(' | ')
  end

  def meta_description
    @meta_description || app_description
  end

  def app_name
    "Open Sustainable Technology"
  end

  def app_description
    'A curated list of open technology projects to sustain a stable climate, energy supply, biodiversity and natural resources.'
  end

  def obfustcate_email(email)
    return unless email.present?
    
    email.split('@').map do |part|
      if part.length > 2
        part.tap { |p| p[1...-1] = "****" }
      else
        part
      end
    end.join('@')
  end

  def distance_of_time_in_words_if_present(time)
    return 'N/A' unless time
    distance_of_time_in_words(time)
  end

  def rounded_number_with_delimiter(number)
    return 0 unless number
    number_with_delimiter(number.round(2))
  end

  def render_markdown(str)
    return '' unless str.present?
    MARKDOWN_RENDERER.to_html(str)
  end

  def render_release_notes(release)
    html = render_markdown(release.body)
    # Allow for HTML wrappers around nested Markdown nodes.
    fragment = Nokogiri::HTML5.fragment(html, max_tree_depth: 2 * Commonmarker::Config::OPTIONS[:parse][:max_nesting_depth])
    headings = fragment.css('h1[id], h2[id], h3[id], h4[id], h5[id], h6[id]')
    return html if headings.empty?

    prefix = "release-#{release.id}-"
    heading_ids = headings.map { |heading| heading['id'] }.to_set
    headings.each { |heading| heading['id'] = prefix + heading['id'] }
    fragment.css('a[href^="#"]').each do |link|
      slug = link['href'].delete_prefix('#')
      link['href'] = "##{prefix}#{slug}" if heading_ids.include?(URI::DEFAULT_PARSER.unescape(slug))
    end
    fragment.to_html
  end

  def bootstrap_icon(symbol, options = {})
    return "" if symbol.nil?
    icon = BootstrapIcons::BootstrapIcon.new(symbol, options)
    content_tag(:svg, icon.path.html_safe, icon.options)
  end
end
