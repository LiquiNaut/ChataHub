# == Schema Information
#
# Table name: guide_sections
#
#  id         :bigint           not null, primary key
#  body       :text             not null
#  title      :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
# One topic on the page about the cabin
class GuideSection < ApplicationRecord
  SUGGESTIONS = [ "Cesta na chatu", "Po príchode", "Voda", "Kúrenie", "Pred odchodom", "Keď sa niečo pokazí" ].freeze

  normalizes :title, :body, with: ->(text) { text.strip }

  validates :title, presence: true, length: { maximum: 60 }, uniqueness: { case_sensitive: false }
  validates :body, presence: true, length: { maximum: 3000 }
end
