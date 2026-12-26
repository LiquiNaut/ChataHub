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
class Photo < ApplicationRecord
  CONTENT_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_SIZE = 20.megabytes
  # A tiny file can unpack into gigabytes
  MAX_PIXELS = 120_000_000
  # Previews lose the GPS position
  PREVIEW = { format: :webp, saver: { strip: true, quality: 80 } }.freeze

  belongs_to :user

  has_one_attached :image do |image|
    image.variant :thumb, resize_to_limit: [ 600, 600 ], **PREVIEW
    image.variant :large, resize_to_limit: [ 1600, 1600 ], **PREVIEW
  end

  validates :taken_on, presence: true
  validate :image_acceptable

  scope :newest, -> { order(taken_on: :desc, id: :desc) }
  scope :last_added, -> { order(created_at: :desc, id: :desc) }

  private

  def image_acceptable
    return errors.add(:image, :blank) unless image.attached?

    errors.add(:image, :wrong_type) unless image.content_type.in?(CONTENT_TYPES)
    errors.add(:image, :too_big) if image.byte_size > MAX_SIZE
  end
end
