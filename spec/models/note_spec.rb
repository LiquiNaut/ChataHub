# == Schema Information
#
# Table name: notes
#
#  id         :bigint           not null, primary key
#  body       :text             not null
#  pinned     :boolean          default(FALSE), not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_notes_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
require "rails_helper"

RSpec.describe Note do
  it { should belong_to(:user) }
  it { should validate_presence_of(:body) }
  it { should validate_length_of(:body).is_at_most(1000) }

  it "refuses only spaces" do
    expect(build(:note, body: " \n ")).not_to be_valid
  end

  it "puts pinned notes first, then the newest" do
    old_pinned = create(:note, pinned: true, created_at: 3.days.ago)
    old = create(:note, created_at: 2.days.ago)
    new = create(:note)
    new_pinned = create(:note, pinned: true, created_at: 1.day.ago)

    expect(Note.on_board).to eq([ new_pinned, old_pinned, new, old ])
  end

  describe ".highlights" do
    it "has the last pinned note and the newest other one" do
      create(:note, pinned: true, created_at: 3.days.ago)
      pinned = create(:note, pinned: true, created_at: 2.days.ago)
      create(:note, created_at: 1.day.ago)
      new = create(:note)

      expect(Note.highlights).to eq([ pinned, new ])
    end

    it "has the two newest without a pinned one" do
      create(:note, created_at: 2.days.ago)
      old = create(:note, created_at: 1.day.ago)
      new = create(:note)

      expect(Note.highlights).to eq([ new, old ])
    end
  end
end
