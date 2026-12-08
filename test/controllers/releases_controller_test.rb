require 'test_helper'

class ReleasesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @project = Project.create!(
      url: 'https://github.com/test/solar-energy',
      name: 'Solar Energy Toolkit',
      repository: { 'language' => 'Python', 'owner' => 'test' },
      reviewed: true
    )
    @release = @project.releases.create!(
      uuid: 'abc123',
      tag_name: 'v1.0.0',
      name: 'v1.0.0',
      body: 'First release',
      published_at: Time.now,
      html_url: 'https://github.com/test/solar-energy/releases/tag/v1.0.0'
    )
  end

  test "release notes preserve GitHub Markdown" do
    markdown = <<~MARKDOWN
      ### Package status

      | Package | Guide |
      | --- | --- |
      | ~~old-name~~ | https://example.org/guide |

      - [x] Published

      First line
      second line

      ```ruby
      puts "ready"
      ```
    MARKDOWN
    @release.update!(body: markdown)
    get project_releases_path(@project)

    assert_response :success
    heading_id = "release-#{@release.id}-package-status"
    assert_select 'h3[id=?] a[href=?]', heading_id, "##{heading_id}"
    assert_select 'table td del', text: 'old-name'
    assert_select 'table td a[href="https://example.org/guide"]', text: 'https://example.org/guide'
    assert_select 'li input[type="checkbox"][checked]'
    assert_select 'p', text: /First line/ do
      assert_select 'br'
    end
    assert_select 'pre[lang="ruby"] code span'
  end

  test "index renders releases" do
    get releases_path
    assert_response :success
    assert_includes assigns(:releases), @release
  end

  test "heading links stay within their release on both indexes" do
    markdown = <<~MARKDOWN
      [Jump to changes](#caf%C3%A9-1)

      ### Café

      ### Café

      [Full notes](https://example.org/notes#café)
      [Outside the notes](#elsewhere)
    MARKDOWN
    @release.update!(body: markdown)
    other = @project.releases.create!(uuid: 'def456', name: 'v2', published_at: Time.current, body: markdown)

    [releases_path, project_releases_path(@project)].each do |path|
      get path
      assert_response :success

      [@release, other].each do |release|
        prefix = "release-#{release.id}-"
        assert_select "#release_#{release.id}" do
          ["café", "café-1"].each do |slug|
            assert_select 'h3[id=?] a.anchor[href=?]', prefix + slug, "##{prefix}#{slug}", count: 1
          end
          assert_select 'a[href=?]', "##{prefix}caf%C3%A9-1", text: 'Jump to changes'
          assert_select 'a[href=?]', 'https://example.org/notes#caf%C3%A9', text: 'Full notes'
          assert_select 'a[href="#elsewhere"]', text: 'Outside the notes'
        end
      end
    end
  end

  test "index returns 404 when page overflows" do
    get releases_path(page: 999)
    assert_response :not_found
  end

  test "index scoped to project returns 404 when page overflows" do
    get project_releases_path(@project, page: 999)
    assert_response :not_found
  end
end
