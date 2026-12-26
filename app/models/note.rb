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
class Note < ApplicationRecord
  belongs_to :user

  normalizes :body, with: ->(body) { body.strip }

  validates :body, presence: true, length: { maximum: 1000 }
  validates :pinned, inclusion: [ true, false ]

  scope :newest, -> { order(created_at: :desc, id: :desc) }
  scope :on_board, -> { order(pinned: :desc).merge(newest) }

  # One pinned at most, so new ones show too
  def self.highlights
    pinned = where(pinned: true).newest.first
    [ pinned, *where.not(id: pinned).newest.limit(pinned ? 1 : 2) ].compact
  end
end
