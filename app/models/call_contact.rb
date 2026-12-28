# == Schema Information
#
# Table name: call_contacts
#
#  id         :bigint           not null, primary key
#  name       :string           not null
#  phone      :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  cabin_id   :bigint           not null
#
# Indexes
#
#  index_call_contacts_on_cabin_id_and_phone  (cabin_id,phone) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (cabin_id => cabins.id)
#
class CallContact < ApplicationRecord
  include HasPhone

  belongs_to :cabin

  validates :name, presence: true, length: { maximum: 80 }
  validates :phone, presence: true, uniqueness: { scope: :cabin_id }
end
