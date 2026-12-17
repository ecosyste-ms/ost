require 'test_helper'

class ContributorsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @visible = Contributor.create!(email: 'seen@example.com', name: 'Seen Person', reviewed_projects_count: 1)
    @hidden = Contributor.create!(email: 'gone@example.com', name: 'Gone Person', reviewed_projects_count: 1, hidden: true)
  end

  test "index lists visible contributors only" do
    get contributors_path

    assert_response :success
    assert_includes response.body, 'Seen Person'
    assert_not_includes response.body, 'Gone Person'
  end

  test "show renders a visible contributor" do
    get contributor_path(@visible)

    assert_response :success
  end

  test "show is not found for a hidden contributor" do
    assert_raises(ActiveRecord::RecordNotFound) { get contributor_path(@hidden) }
  end
end
