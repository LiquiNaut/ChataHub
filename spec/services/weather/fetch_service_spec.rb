require "rails_helper"

RSpec.describe Weather::FetchService do
  let(:today) { Date.current }
  let(:daily) do
    { time: [ today, today + 1, today + 2 ].map(&:iso8601), weather_code: [ 0, 61, nil ], temperature_2m_max: [ 6.3, 4, nil ],
      temperature_2m_min: [ -1.5, 0.2, nil ], precipitation_probability_max: [ 15, nil, nil ],
      apparent_temperature_max: [ 2.7, nil, nil ], apparent_temperature_min: [ -4.6, nil, nil ], rain_sum: [ 1.25, nil, nil ],
      snowfall_sum: [ 0, nil, nil ], wind_speed_10m_max: [ 4.2, nil, nil ], wind_gusts_10m_max: [ 8.3, nil, nil ],
      sunrise: [ "#{today}T07:37", nil, nil ], sunset: [ "#{today}T15:55", nil, nil ] }
  end
  # Four hours, the last one incomplete
  let(:hourly) do
    { time: (0..3).map { |hour| "#{today}T0#{hour}:00" }, weather_code: [ 0, 61, 3, nil ], temperature_2m: [ 2.7, 2.4, 2, nil ],
      precipitation_probability: [ 0, 40, nil, nil ], is_day: [ 0, 0, 0, 0 ] }
  end

  def answer(status: 200, body: { daily:, hourly: }.to_json)
    stub_request(:get, /\Ahttps:\/\/api\.open-meteo\.com\/v1\/forecast/).to_return(status:, body:)
  end

  it "stores complete days and drops old ones" do
    create(:weather_day, date: today - 1)
    create(:weather_day, date: today, code: 95)
    answer

    described_class.new.call

    expect(WeatherDay.order(:date).pluck(:date, :code, :temperature_max, :temperature_min, :rain_probability))
      .to eq([ [ today, 0, 6.3, -1.5, 15 ], [ today + 1, 61, 4.0, 0.2, nil ] ])
  end

  it "keeps the details and three-hour steps, without what is missing" do
    answer
    described_class.new.call
    first, second = WeatherDay.order(:date).to_a

    expect(first.details).to include("feels_max" => 2.7, "feels_min" => -4.6, "rain" => 1.25, "wind" => 4.2, "gusts" => 8.3,
                                     "sunrise" => "7:37", "sunset" => "15:55")
    expect(first.hours.sole).to have_attributes(hour: 0, kind: :rain, temperature: 2.7, rain_probability: 40, night?: true)
    expect(second.details.compact).to eq("hours" => [])
  end

  it "moves the time even when the forecast is the same" do
    answer
    described_class.new.call
    WeatherDay.update_all(updated_at: 1.day.ago)

    described_class.new.call

    expect(WeatherDay.pluck(:updated_at)).to all(be > 1.minute.ago)
  end

  it "can be tried again when the service is down" do
    [ 429, 500, 503 ].each do |status|
      answer(status:)
      expect { described_class.new.call }.to raise_error(Weather::Unavailable)
    end
    stub_request(:get, /open-meteo/).to_timeout
    expect { described_class.new.call }.to raise_error(Weather::Unavailable)
  end

  it "keeps the last forecast after a refusal or a strange answer" do
    create(:weather_day, date: today)
    [ { status: 400, body: '{"reason":"bad"}' }, { body: "<html>" }, { body: "[]" }, { body: "{}" }, { body: { daily: }.to_json },
      { body: { daily: daily.merge(time: []), hourly: }.to_json }, { body: { daily: daily.transform_values { [] }, hourly: }.to_json },
      { body: { daily: daily.merge(weather_code: %w[a b c]), hourly: }.to_json }, { body: { daily: daily.merge(sunrise: %w[a b c]), hourly: }.to_json },
      { body: { daily:, hourly: hourly.merge(temperature_2m: %w[a b c d]) }.to_json } ].each do |response|
      answer(**response)
      expect { described_class.new.call }.to raise_error(Weather::Rejected)
    end
    expect(WeatherDay.count).to eq(1)
  end
end
