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
FactoryBot.define do
  factory :payment do
    reservation
    amount_cents { reservation.total_cents }
    provider { :stripe }
    sequence(:provider_payment_id) { |n| "cs_test_factory_#{n}" }

    trait :paid do
      status { :paid }
      paid_at { Time.current }
    end
  end
end
