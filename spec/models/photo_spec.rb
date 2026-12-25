# == Schema Information
#
# Table name: photos
#
#  id         :bigint           not null, primary key
#  taken_on   :date             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_photos_on_taken_on  (taken_on)
#  index_photos_on_user_id   (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
require "rails_helper"

RSpec.describe Photo do
  it { should belong_to(:user) }

  it "needs an image" do
    expect(build(:photo, image: nil)).not_to be_valid
  end

  it "refuses a big file" do
    photo = build(:photo)
    photo.image.blob.byte_size = Photo::MAX_SIZE + 1

    expect(photo).not_to be_valid
    expect(photo.errors.full_messages).to eq([ "Súbor môže mať najviac 20 MB" ])
  end
end
