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
FactoryBot.define do
  factory :reservation do
    user
    cabin
    check_in { Date.current + 7 }
    check_out { check_in + 2 }

    trait :block do
      kind { :block }
      user factory: %i[user owner]
    end
  end
end
