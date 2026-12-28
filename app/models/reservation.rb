# == Schema Information
#
# Table name: reservations
#
#  id                           :bigint           not null, primary key
#  agreed_at                    :datetime
#  arrival_reminded_at          :datetime
#  check_in                     :date             not null
#  check_out                    :date             not null
#  extra_guests_count           :integer          default(0), not null
#  kind                         :integer          default("stay"), not null
#  note                         :text
#  overdue_reminded_at          :datetime
#  payment_reminded_at          :datetime
#  price_per_person_night_cents :integer          not null
#  status                       :integer          default("confirmed"), not null
#  total_cents                  :integer          not null
#  created_at                   :datetime         not null
#  updated_at                   :datetime         not null
#  cabin_id                     :bigint           not null
#  user_id                      :bigint           not null
#
# Indexes
#
#  index_reservations_on_cabin_id  (cabin_id)
#  index_reservations_on_user_id   (user_id)
#  reservations_no_overlap         (cabin_id, daterange(check_in, check_out)) WHERE (status <> 1) USING gist
#
# Foreign Keys
#
#  fk_rails_...  (cabin_id => cabins.id)
#  fk_rails_...  (user_id => users.id)
#
class Reservation < ApplicationRecord
  belongs_to :user
  belongs_to :cabin
  has_many :reservation_companions, dependent: :destroy
  has_many :companions, through: :reservation_companions, source: :user
  has_many :payments, dependent: :restrict_with_error

  # Ticked in the form, agreed_at stays
  attribute :agreed, :boolean, default: false

  enum :kind, { stay: 0, block: 1 }, default: :stay, validate: true
  enum :status, { confirmed: 0, cancelled: 1, no_show: 2 }, default: :confirmed, validate: true

  # Half-open [check_in, check_out)
  scope :overlapping, ->(from, to) { where(check_in: ...to).where("check_out > ?", from) }
  scope :upcoming, -> { where(check_out: Date.current..).order(:check_in) }
  scope :past, -> { where(check_out: ...Date.current).order(check_in: :desc) }

  PAYMENT_DUE_DAYS = 7
  ARRIVAL_REMINDER_DAYS = 3
  MAX_EXTRA_GUESTS = 20
  MAX_NIGHTS = 30
  MAX_AHEAD = 2.years

  # Later bookings catch up until the day before
  scope :arriving_soon, -> { stay.confirmed.where(check_in: (Date.current + 1)..(Date.current + ARRIVAL_REMINDER_DAYS)) }

  # Same rule as payment_state
  scope :unpaid, -> {
    next none unless Payments.enabled?

    stay.confirmed.where(total_cents: 1.., check_out: Payments.since..)
        .where.not(id: Payment.where(status: %i[paid verifying]).select(:reservation_id))
  }
  scope :verifying_payment, -> { where(id: Payment.verifying.select(:reservation_id)) }
  scope :awaiting_payment, -> { unpaid.where(check_out: ...Date.current) }
  scope :overdue, -> { unpaid.where(check_out: ...(Date.current - PAYMENT_DUE_DAYS)) }

  normalizes :note, with: ->(note) { note.strip.presence }

  validates :check_in, :check_out, presence: true
  validates :extra_guests_count, numericality: { only_integer: true, in: 0..MAX_EXTRA_GUESTS, message: :out_of_range }
  validates :note, length: { maximum: 500 }
  validate :booker_not_companion
  validate :companions_have_access, on: :create
  validate :check_out_after_check_in
  validate :check_in_not_in_past, on: :create
  validate :stay_not_too_long, on: :create, if: :stay?
  validate :dates_not_too_far, on: :create
  validate :dates_available, unless: :cancelled?
  validate :booker_has_no_debt, on: :create, if: :stay?
  validate :agreed_by_phone, on: :create, if: :stay?

  before_validation :snapshot_price, on: :create
  before_validation :drop_people, if: :block?
  before_validation :compute_total
  before_create -> { self.agreed_at = Time.current if stay? && agreed }
  after_commit -> { CalendarSignal.broadcast }, if: -> { previously_new_record? || saved_change_to_status? }
  after_update_commit :close_open_payments, if: -> { saved_change_to_status? && !confirmed? }

  def nights
    return 0 unless check_in && check_out

    (check_out - check_in).to_i
  end

  # Booker, companions and guests
  def persons
    return 0 if block?

    1 + companions.length + extra_guests_count.to_i
  end

  # Names, then "2 hostia"
  def people
    names = [ user, *companions ].map(&:name)
    names << I18n.t("reservations.guests", count: extra_guests_count).delete_prefix("+ ") if extra_guests_count.positive?
    names
  end

  def companion_ids=(ids)
    super(ids.compact_blank.map(&:to_i).uniq)
  end

  def due_on
    check_out + PAYMENT_DUE_DAYS
  end

  # :paid, :verifying, :overdue, :unpaid, nil when nothing is owed
  def payment_state
    return :paid if paid?
    return :verifying if payments.any?(&:verifying?)
    return unless owed?

    Date.current > due_on ? :overdue : :unpaid
  end

  def payable?
    payment_state.in?(%i[unpaid overdue])
  end

  def paid?
    payments.any?(&:paid?)
  end

  def money_sent?
    payment_state.in?(%i[paid verifying])
  end

  # Stay until check-in day, block until it ends
  def cancellable?
    confirmed? && Date.current <= (block? ? check_out - 1 : check_in)
  end

  def cancel!
    cancelled! unless cancelled?
  end

  # After check-in day, until due date
  def no_show_markable?
    stay? && confirmed? && Date.current > check_in && Date.current <= due_on
  end

  def mark_no_show!
    no_show! unless no_show?
  end

  # DB constraint catches concurrent bookings
  def save(...)
    super
  rescue ActiveRecord::ExclusionViolation
    add_overlap_error
    false
  end

  def save!(...)
    super
  rescue ActiveRecord::ExclusionViolation
    add_overlap_error
    raise ActiveRecord::RecordInvalid, self
  end

  private

  def close_open_payments
    payments.pending.each { |payment| ClosePaymentJob.perform_later(payment) }
  end

  def owed?
    stay? && confirmed? && total_cents.positive? && Payments.enabled? && check_out >= Payments.since
  end

  def snapshot_price
    self.price_per_person_night_cents = cabin&.price_per_person_night_cents
  end

  # Nobody stays, nothing to pay
  def drop_people
    self.extra_guests_count = 0
    self.companions = [] if companions.any?
  end

  def compute_total
    return unless price_per_person_night_cents

    self.total_cents = price_per_person_night_cents * persons * nights
  end

  def booker_not_companion
    errors.add(:companions, :includes_booker) if companions.include?(user)
  end

  # The form may be older
  def companions_have_access
    errors.add(:companions, :no_access) if companions.any?(&:access_revoked?)
  end

  def booker_has_no_debt
    errors.add(:base, :overdue_payment) if user&.reservations&.overdue&.exists?
  end

  # We can only ask, not check the call
  def agreed_by_phone
    errors.add(:agreed, :accepted) if !agreed && cabin && user && cabin.contacts_to_call(user).any?
  end

  def check_out_after_check_in
    return unless check_in && check_out
    return if check_out > check_in

    errors.add(:check_out, :after_check_in)
  end

  # Blocks may be longer
  def stay_not_too_long
    errors.add(:check_out, :too_long_stay, count: MAX_NIGHTS) if nights > MAX_NIGHTS
  end

  def dates_not_too_far
    errors.add(:check_out, :too_far) if check_out && check_out > MAX_AHEAD.from_now.to_date
  end

  def dates_available
    return unless cabin && check_in && check_out
    # Absurd dates overflow in Postgres
    return if errors.include?(:check_in) || errors.include?(:check_out)

    taken = Reservation.where(cabin: cabin).where.not(status: :cancelled).where.not(id: id).overlapping(check_in, check_out)
    add_overlap_error if taken.exists?
  end

  def add_overlap_error
    errors.add(:base, :overlap)
  end

  def check_in_not_in_past
    return unless check_in
    return if check_in >= Date.current

    errors.add(:check_in, :in_past)
  end
end
