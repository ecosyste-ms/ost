class Owner < ApplicationRecord
  validates :login, presence: true

  scope :visible, -> { where(hidden: false) }
  scope :hidden, -> { where(hidden: true) }
  scope :with_login, ->(login) { where('lower(login) = ?', login.to_s.downcase) }

  def self.hidden_login?(login)
    return false if login.blank?
    hidden.with_login(login).exists?
  end

  def self.hidden_logins
    hidden.pluck(:login).map(&:downcase).to_set
  end

  def self.hide(login)
    owner = with_login(login).first || create!(login: login.to_s.downcase)
    owner.update!(hidden: true)
    owner
  end
end
