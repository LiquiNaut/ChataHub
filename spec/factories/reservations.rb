# == Schema Information
#
# Table name: reservations
#
#  id                           :bigint           not null, primary key
#  check_in                     :date             not null
#  check_out                    :date             not null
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
  end
end
