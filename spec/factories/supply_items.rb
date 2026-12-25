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
FactoryBot.define do
  factory :supply_item do
    user
    name { "Káva" }
  end
end
