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
FactoryBot.define do
  factory :guide_section do
    sequence(:title) { |n| "Časť #{n}" }
    body { "Hlavný uzáver je v pivnici." }
  end
end
