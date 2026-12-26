# == Schema Information
#
# Table name: users
#
#  id                     :bigint           not null, primary key
#  calendar_token         :string
#  email                  :string           default(""), not null
#  encrypted_password     :string           default(""), not null
#  invitation_accepted_at :datetime
#  invitation_created_at  :datetime
#  invitation_limit       :integer
#  invitation_sent_at     :datetime
#  invitation_token       :string
#  invitations_count      :integer          default(0)
#  invited_by_type        :string
#  name                   :string           not null
#  phone                  :string
#  remember_created_at    :datetime
#  reset_password_sent_at :datetime
#  reset_password_token   :string
#  role                   :integer          default("member"), not null
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  invited_by_id          :bigint
#
# Indexes
#
#  index_users_on_calendar_token        (calendar_token) UNIQUE
#  index_users_on_email                 (email) UNIQUE
#  index_users_on_invitation_token      (invitation_token) UNIQUE
#  index_users_on_invited_by            (invited_by_type,invited_by_id)
#  index_users_on_invited_by_id         (invited_by_id)
#  index_users_on_reset_password_token  (reset_password_token) UNIQUE
#
class User < ApplicationRecord
  # First guesses of every attacker
  COMMON_PASSWORDS = %w[
    1234567890 0123456789 0987654321 12345678910 1234567891 123456789a a123456789 1q2w3e4r5t 1qaz2wsx3edc qwertyuiop
    qwertzuiop qwerty12345 qwerty123456 password12 password123 password1234 passw0rd123 heslo12345 heslo123456
    mojeheslo1 mojeheslo123 slovensko1 slovensko123 chatahub123 iloveyou123 administrator
  ].freeze
  PHONE_FORMAT = /\A\+[1-9]\d{7,14}\z/

  # No :registerable, accounts come from invitations
  devise :invitable, :database_authenticatable, :recoverable, :rememberable, :validatable

  enum :role, { member: 0, owner: 1, admin: 2 }, default: :member, validate: true

  has_many :reservations, dependent: :restrict_with_error
  has_many :reservation_companions, dependent: :restrict_with_error
  has_many :notes, dependent: :restrict_with_error
  has_many :supply_items, dependent: :restrict_with_error
  has_many :photos, dependent: :restrict_with_error

  normalizes :phone, with: ->(phone) { phone.gsub(/[\s\-()]/, "").sub(/\A00/, "+").presence }

  validates :name, presence: true, length: { maximum: 80 }
  validate :password_not_common, if: -> { password.present? }
  validates :phone, format: { with: PHONE_FORMAT }, allow_nil: true
  validate :keeps_an_admin, if: -> { role_changed? && role_was == "admin" }

  # Devise accepts a blank one and changes nothing
  def change_password(attributes)
    return update_with_password(attributes) if attributes[:password].present?

    errors.add(:password, :blank)
    false
  end

  # Malformed tokens never reach the database
  def self.find_by_calendar_feed_token(token)
    find_by(calendar_token: token) if token.is_a?(String) && token.match?(/\A[[:alnum:]]{36}\z/)
  end

  def reset_calendar_token!
    update_attribute(:calendar_token, SecureRandom.base58(36))
  end

  # Devise emails go through Sidekiq
  def send_devise_notification(notification, *args)
    devise_mailer.public_send(notification, self, *args).deliver_later
  end

  private

  # Repeated characters are just as weak
  def password_not_common
    guess = password.downcase
    errors.add(:password, :too_common) if guess.in?(COMMON_PASSWORDS) || guess.chars.uniq.size < 4 || guess == email
  end

  # Accepting an invitation is no change
  def send_password_change_notification?
    super && !saved_change_to_invitation_accepted_at?
  end

  def keeps_an_admin
    errors.add(:role, "posledný admin nemôže prísť o rolu") unless User.admin.where.not(id:).exists?
  end
end
