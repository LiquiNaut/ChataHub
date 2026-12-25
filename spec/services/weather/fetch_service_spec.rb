require "rails_helper"

RSpec.describe Weather::FetchService do
  let(:today) { Date.current }
  let(:daily) do
    { time: [ today, today + 1, today + 2 ].map(&:iso8601), weather_code: [ 0, 61, nil ], temperature_2m_max: [ 6.3, 4, nil ],
      temperature_2m_min: [ -1.5, 0.2, nil ], precipitation_probability_max: [ 15, nil, nil ] }
  end

  def answer(status: 200, body: { daily: }.to_json)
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
    [ { status: 400, body: '{"reason":"bad"}' }, { body: "<html>" }, { body: "[]" }, { body: "{}" }, { body: { daily: daily.merge(time: []) }.to_json },
      { body: { daily: daily.transform_values { [] } }.to_json }, { body: { daily: daily.merge(weather_code: %w[a b c]) }.to_json } ].each do |response|
      answer(**response)
      expect { described_class.new.call }.to raise_error(Weather::Rejected)
    end
    expect(WeatherDay.count).to eq(1)
  end
end
