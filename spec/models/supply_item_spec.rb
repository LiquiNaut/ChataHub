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
require "rails_helper"

RSpec.describe SupplyItem do
  it { should belong_to(:user) }
  it { should validate_presence_of(:name) }
  it { should validate_length_of(:name).is_at_most(60) }

  it "puts missing things first" do
    done = create(:supply_item, done: true, created_at: 2.days.ago)
    missing = create(:supply_item)

    expect(SupplyItem.on_board).to eq([ missing, done ])
  end
end
