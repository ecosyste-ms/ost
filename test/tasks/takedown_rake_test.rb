require "test_helper"
require "rake"

class TakedownRakeTest < ActiveSupport::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("takedown:hide_user")
    ENV.delete("LOGIN")
    ENV.delete("EMAIL")

    @project = Project.create!(
      url: "https://github.com/org/solar",
      reviewed: true,
      keywords: ["solar"],
      category: "Energy",
      commits: {
        "total_committers" => 2,
        "committers" => [
          { "name" => "Keep Me", "email" => "keep@example.com", "login" => "keeper", "count" => 5 },
          { "name" => "Hide Me", "email" => "Hide@Example.com", "login" => "Target", "count" => 3 }
        ],
        "past_year_committers" => [
          { "name" => "Hide Me", "email" => "Hide@Example.com", "login" => "Target", "count" => 1 }
        ]
      }
    )
    @other_project = Project.create!(
      url: "https://github.com/org/wind",
      commits: { "committers" => [{ "name" => "Keep Me", "email" => "keep@example.com", "count" => 2 }] }
    )
    @target = Contributor.create!(
      email: "Hide@Example.com",
      login: "Target",
      name: "Hide Me",
      profile: { "location" => "Somewhere" },
      topics: ["solar"],
      categories: ["Energy"],
      reviewed_project_ids: [@project.id],
      reviewed_projects_count: 1
    )
    @keeper = Contributor.create!(email: "keep@example.com", login: "keeper", name: "Keep Me", reviewed_projects_count: 1)
  end

  teardown do
    ENV.delete("LOGIN")
    ENV.delete("EMAIL")
  end

  test "hide_committer hides the contributor and scrubs project committer lists" do
    ENV["EMAIL"] = "hide@example.com"

    output, = capture_io { Rake::Task["takedown:hide_committer"].execute }

    @target.reload
    assert @target.hidden?
    assert_nil @target.name
    assert_nil @target.login
    assert_equal({}, @target.profile)
    assert_equal [], @target.topics
    assert_equal 0, @target.reviewed_projects_count
    assert_not @keeper.reload.hidden?

    commits = @project.reload.commits
    assert_equal ["keep@example.com"], commits["committers"].map { |c| c["email"] }
    assert_equal [], commits["past_year_committers"]
    assert_equal 2, commits["total_committers"]
    assert_equal 1, @other_project.reload.commits["committers"].length

    assert_includes output, "[ost] hidden 1 contributor record(s) for hide@example.com"
    assert_includes output, "[ost] scrubbed 1 project committer list(s) for hide@example.com"
  end

  test "hide_committer creates a hidden row for an unknown address" do
    ENV["EMAIL"] = "New@Example.com"

    capture_io { Rake::Task["takedown:hide_committer"].execute }

    assert Contributor.find_by(email: "new@example.com").hidden?
  end

  test "hide_user finds addresses by login in contributors and committer lists" do
    @other_project.update!(commits: { "committers" => [
      { "name" => "Hide Me", "email" => "second@example.com", "login" => "target", "count" => 1 }
    ] })
    ENV["LOGIN"] = "TARGET"

    output, = capture_io { Rake::Task["takedown:hide_user"].execute }

    assert @target.reload.hidden?
    assert Contributor.find_by(email: "second@example.com").hidden?
    assert_not @keeper.reload.hidden?
    assert_equal ["keep@example.com"], @project.reload.commits["committers"].map { |c| c["email"] }
    assert_equal [], @other_project.reload.commits["committers"]
    assert_includes output, "[ost] hidden 2 contributor record(s) for TARGET"
    assert_includes output, "[ost] scrubbed 2 project committer list(s) for TARGET"
  end

  test "hide_user hides the owner, removes their projects and blocks new ones" do
    owned = Project.create!(url: "https://github.com/Target/tool", repository: { "owner" => "Target" })
    unsynced = Project.create!(url: "https://github.com/target/other")
    issue = Issue.create!(project: owned, title: "Issue")
    ENV["LOGIN"] = "Target"

    output, = capture_io { Rake::Task["takedown:hide_user"].execute }

    assert Owner.find_by(login: "target").hidden?
    assert_not Project.exists?(owned.id)
    assert_not Project.exists?(unsynced.id)
    assert_not Issue.exists?(issue.id)
    assert Project.exists?(@project.id)
    assert_includes output, "[ost] hidden owner target"
    assert_includes output, "[ost] destroyed 2 projects for Target"

    assert_not Project.create(url: "https://github.com/target/tool").persisted?
    assert_not Project.find_or_create_by(url: "https://github.com/TARGET/again").persisted?
    assert Project.create(url: "https://github.com/targets/tool").persisted?
    assert Project.create(url: "https://gitlab.com/target/tool").persisted?
  end

  test "hide_user removes unsynced projects under other GitHub URL forms" do
    pages = Project.create!(url: "https://target.github.io/tool")
    http = Project.create!(url: "http://github.com/target/http-tool")
    www = Project.create!(url: "https://www.github.com/Target/www-tool")
    similar = Project.create!(url: "https://targets.github.io/tool")
    site = Project.create!(url: "https://target.github.io")
    ENV["LOGIN"] = "target"

    capture_io { Rake::Task["takedown:hide_user"].execute }

    assert_not Project.exists?(site.id)
    assert_not Project.create(url: "https://target.github.io/").persisted?
    assert Project.create(url: "https://targets.github.io").persisted?
    assert_not Project.exists?(pages.id)
    assert_not Project.exists?(http.id)
    assert_not Project.exists?(www.id)
    assert Project.exists?(similar.id)
  end

  test "hide_user keeps a project on another host with the same owner login" do
    gitlab = Project.create!(
      url: "https://gitlab.com/target/tool",
      repository: { "owner" => "target", "host" => { "name" => "GitLab" } }
    )
    ENV["LOGIN"] = "target"

    capture_io { Rake::Task["takedown:hide_user"].execute }

    assert Project.exists?(gitlab.id)
  end

  test "hide_user hides addresses that only appear with the login in the owner's own projects" do
    Project.create!(
      url: "https://github.com/target/tool",
      commits: { "committers" => [{ "name" => "Hide Me", "email" => "private@example.com", "login" => "target", "count" => 4 }] }
    )
    @other_project.update!(commits: { "committers" => [
      { "name" => "Hide Me", "email" => "private@example.com", "count" => 1 }
    ] })
    ENV["LOGIN"] = "target"

    capture_io { Rake::Task["takedown:hide_user"].execute }

    assert Contributor.find_by(email: "private@example.com").hidden?
    assert_equal [], @other_project.reload.commits["committers"]
  end

  test "report counts only exact address matches in committer lists" do
    @other_project.update!(commits: { "committers" => [
      { "name" => "Someone Else", "email" => "unhide@example.com", "count" => 1 }
    ] })
    ENV["EMAIL"] = "hide@example.com"

    output, = capture_io { Rake::Task["takedown:report"].execute }

    assert_includes output, "committer_lists=1"
  end

  test "hide_user deletes issues the user opened on other projects" do
    theirs = Issue.create!(project: @project, number: 1, title: "Theirs", user: "Target")
    other = Issue.create!(project: @project, number: 2, title: "Other", user: "keeper")
    ENV["LOGIN"] = "target"

    output, = capture_io { Rake::Task["takedown:hide_user"].execute }

    assert_not Issue.exists?(theirs.id)
    assert Issue.exists?(other.id)
    assert_includes output, "[ost] deleted 1 issue(s) opened by target"
  end

  test "a later issue sync skips issues opened by a hidden user" do
    Owner.hide("target")
    list_url = "https://issues.ecosyste.ms/api/v1/hosts/GitHub/repositories/org%2Fsolar/issues"
    stub_request(:get, "https://issues.ecosyste.ms/api/v1/repositories/lookup?url=https://github.com/org/solar")
      .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: { "issues_url" => list_url }.to_json)
    stub_request(:get, "#{list_url}?per_page=1000&pull_request=false")
      .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: [
        { "number" => 1, "title" => "Theirs", "user" => "Target" },
        { "number" => 2, "title" => "Other", "user" => "keeper" }
      ].to_json)

    @project.sync_issues

    assert_equal ["keeper"], @project.issues.pluck(:user)
  end

  test "a later sync leaves a hidden contributor hidden" do
    ENV["EMAIL"] = "hide@example.com"
    capture_io { Rake::Task["takedown:hide_committer"].execute }

    stub_request(:get, "https://commits.ecosyste.ms/api/v1/repositories/lookup?url=https://github.com/org/solar")
      .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: {
        "total_committers" => 2,
        "committers" => [
          { "name" => "Keep Me", "email" => "keep@example.com", "login" => "keeper", "count" => 5 },
          { "name" => "Hide Me", "email" => "Hide@Example.com", "login" => "Target", "count" => 3 }
        ]
      }.to_json)

    @project.fetch_commits
    @project.update_committers

    assert_equal ["keep@example.com"], @project.reload.commits["committers"].map { |c| c["email"] }
    @target.reload
    assert @target.hidden?
    assert_nil @target.name
    assert_equal 1, Contributor.where("lower(email) = ?", "hide@example.com").count
    assert_includes @keeper.reload.reviewed_project_ids, @project.id
  end

  test "hide_user and hide_committer abort without their argument" do
    assert_raises(SystemExit) { capture_io { Rake::Task["takedown:hide_user"].execute } }
    assert_raises(SystemExit) { capture_io { Rake::Task["takedown:hide_committer"].execute } }
  end

  test "report counts hidden and visible contributors for a login" do
    ENV["LOGIN"] = "target"

    output, = capture_io { Rake::Task["takedown:report"].execute }
    assert_includes output, "[ost] target: owner=none projects=0"
    assert_includes output, "[ost] target: contributors hidden=0 visible=1 committer_lists=1"

    capture_io { Rake::Task["takedown:hide_user"].execute }
    output, = capture_io { Rake::Task["takedown:report"].execute }
    assert_includes output, "[ost] target: owner=hidden projects=0"

    ENV.delete("LOGIN")
    ENV["EMAIL"] = "hide@example.com"
    output, = capture_io { Rake::Task["takedown:report"].execute }
    assert_includes output, "[ost] hide@example.com: contributors hidden=1 visible=0 committer_lists=0"
  end

  test "report aborts without LOGIN or EMAIL" do
    assert_raises(SystemExit) { capture_io { Rake::Task["takedown:report"].execute } }
  end
end
