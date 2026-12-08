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
    assert_select 'h3#package-status a[href="#package-status"]'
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

  test "index returns 404 when page overflows" do
    get releases_path(page: 999)
    assert_response :not_found
  end

  test "index scoped to project returns 404 when page overflows" do
    get project_releases_path(@project, page: 999)
    assert_response :not_found
  end
end
