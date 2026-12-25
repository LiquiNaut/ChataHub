# == Schema Information
#
# Table name: weather_days
#
#  id               :bigint           not null, primary key
#  code             :integer          not null
#  date             :date             not null
#  rain_probability :integer
#  temperature_max  :float            not null
#  temperature_min  :float            not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#
# Indexes
#
#  index_weather_days_on_date  (date) UNIQUE
#
FactoryBot.define do
  factory :weather_day do
    sequence(:date) { |n| Date.current + n }
    code { 3 }
    temperature_max { 6.4 }
    temperature_min { -0.4 }
    rain_probability { 70 }
  end
end
