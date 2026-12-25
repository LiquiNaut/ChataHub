# == Schema Information
#
# Table name: payments
#
#  id                  :bigint           not null, primary key
#  amount_cents        :integer          not null
#  paid_at             :datetime
#  provider            :string           not null
#  status              :integer          default("pending"), not null
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  provider_payment_id :string
#  reservation_id      :bigint           not null
#
# Indexes
#
#  index_payments_on_provider_and_provider_payment_id  (provider,provider_payment_id) UNIQUE
#  index_payments_on_reservation_id                    (reservation_id)
#  index_payments_one_open_per_reservation             (reservation_id) UNIQUE WHERE (status = ANY (ARRAY[0, 3]))
#  index_payments_one_paid_per_reservation             (reservation_id) UNIQUE WHERE (status = 1)
#
# Foreign Keys
#
#  fk_rails_...  (reservation_id => reservations.id)
#
class Payment < ApplicationRecord
  belongs_to :reservation

  enum :status, { pending: 0, paid: 1, failed: 2, verifying: 3 }, default: :pending, validate: true
  enum :provider, { stripe: "stripe" }, validate: true

  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :paid_at, presence: true, if: :paid?
  validates :paid_at, absence: true, unless: :paid?

  # Webhook lost or check failed
  scope :unresolved, -> { where(status: %i[pending verifying], updated_at: ..1.hour.ago).where.not(provider_payment_id: nil) }

  # Year of payment in local time
  def self.received_by_year
    paid.pluck(:paid_at, :amount_cents).group_by { |paid_at, _| paid_at.year }
        .transform_values { |rows| rows.sum(&:last) }
  end

  # Stripe took the money, confirm in background
  def verify!
    self.class.pending.where(id:).update_all(status: :verifying, updated_at: Time.current)
    ConfirmPaymentJob.perform_later(provider_payment_id)
    reload
  end
end
