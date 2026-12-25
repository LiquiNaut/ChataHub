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

  validates :name, presence: true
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

  def keeps_an_admin
    errors.add(:role, "posledný admin nemôže prísť o rolu") unless User.admin.where.not(id:).exists?
  end
end
