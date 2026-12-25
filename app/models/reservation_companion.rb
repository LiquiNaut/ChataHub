# == Schema Information
#
# Table name: reservation_companions
#
#  id             :bigint           not null, primary key
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  reservation_id :bigint           not null
#  user_id        :bigint           not null
#
# Indexes
#
#  index_reservation_companions_on_reservation_id_and_user_id  (reservation_id,user_id) UNIQUE
#  index_reservation_companions_on_user_id                     (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (reservation_id => reservations.id) ON DELETE => cascade
#  fk_rails_...  (user_id => users.id)
#
class ReservationCompanion < ApplicationRecord
  belongs_to :reservation
  belongs_to :user
end
