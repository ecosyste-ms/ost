namespace :takedown do
  desc "Hide a user, remove their projects and issues and scrub them from project committer lists. LOGIN=username"
  task hide_user: :environment do
    login = ENV['LOGIN']
    abort "LOGIN is required" if login.blank?

    owner = Owner.hide(login)
    puts "[ost] hidden owner #{owner.login}"

    emails = Contributor.for_login(login).pluck(:email).compact.map(&:downcase).to_set
    emails.merge(Project.committer_emails_for_login(login))

    destroyed = 0
    Project.for_owner(login).find_each do |project|
      puts "[ost] destroying #{project.url}"
      project.destroy
      destroyed += 1
    end
    puts "[ost] destroyed #{destroyed} projects for #{login}"

    issues = Issue.for_login(login).delete_all
    puts "[ost] deleted #{issues} issue(s) opened by #{login}"

    contributors = 0
    projects = 0
    emails.each do |email|
      result = Contributor.hide_email(email)
      contributors += result[:contributors]
      projects += result[:projects]
    end

    puts "[ost] hidden #{contributors} contributor record(s) for #{login}"
    puts "[ost] scrubbed #{projects} project committer list(s) for #{login}"
  end

  desc "Hide a contributor by email and scrub them from project committer lists. EMAIL=addr"
  task hide_committer: :environment do
    email = ENV['EMAIL']
    abort "EMAIL is required" if email.blank?

    result = Contributor.hide_email(email)

    puts "[ost] hidden #{result[:contributors]} contributor record(s) for #{email}"
    puts "[ost] scrubbed #{result[:projects]} project committer list(s) for #{email}"
  end

  # A hidden row keeps only its address, so a login reports nothing once hidden.
  desc "Report what exists for a contributor. LOGIN=username and/or EMAIL=addr"
  task report: :environment do
    login = ENV['LOGIN']
    email = ENV['EMAIL']
    abort "LOGIN or EMAIL is required" if login.blank? && email.blank?

    emails = Set.new
    emails << email.downcase if email.present?
    if login.present?
      emails.merge(Contributor.for_login(login).pluck(:email).compact.map(&:downcase))
      emails.merge(Project.committer_emails_for_login(login))
    end
    hidden = Contributor.hidden.where('lower(email) IN (?)', emails.to_a).count
    visible = Contributor.visible.where('lower(email) IN (?)', emails.to_a).count
    projects = emails.sum do |e|
      Project.committer_email(e).count { |p| p.without_hidden_committers(p.commits, Set[e]) != p.commits }
    end

    if login.present?
      owner = Owner.with_login(login).first
      state = owner ? (owner.hidden? ? 'hidden' : 'visible') : 'none'
      puts "[ost] #{login}: owner=#{state} projects=#{Project.for_owner(login).count} issues=#{Issue.for_login(login).count}"
    end
    puts "[ost] #{[login, email].compact_blank.join(' ')}: contributors hidden=#{hidden} visible=#{visible} committer_lists=#{projects}"
  end
end
