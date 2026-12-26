# == Schema Information
#
# Table name: supply_items
#
#  id         :bigint           not null, primary key
#  done       :boolean          default(FALSE), not null
#  name       :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_supply_items_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class SupplyItem < ApplicationRecord
  belongs_to :user

  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true, length: { maximum: 60 }
  validates :done, inclusion: [ true, false ]

  # Missing things first
  scope :on_board, -> { order(:done, :created_at, :id) }
end
