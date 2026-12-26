# == Schema Information
#
# Table name: weather_days
#
#  id               :bigint           not null, primary key
#  code             :integer          not null
#  date             :date             not null
#  details          :jsonb            not null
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

    trait :detailed do
      details do
        { feels_max: 3.2, feels_min: -4.6, rain: 1.25, snow: 0, wind: 12.4, gusts: 31.7, sunrise: "7:38", sunset: "15:57",
          hours: (0..21).step(3).map { |hour| { hour:, code: hour < 12 ? 0 : 61, temperature: hour / 3.0, rain_probability: hour * 3, night: hour < 7 || hour > 16 } } }
      end
    end
  end
end
