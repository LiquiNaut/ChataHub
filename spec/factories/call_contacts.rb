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
FactoryBot.define do
  factory :call_contact do
    cabin { Cabin.first || association(:cabin) }
    name { "Babka" }
    phone { "+421900111222" }
  end
end
