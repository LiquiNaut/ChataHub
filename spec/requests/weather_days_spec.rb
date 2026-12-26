require "rails_helper"

RSpec.describe "Weather of a day", type: :request do
  let(:date) { Date.current + 2 }

  it "needs signing in" do
    get weather_day_path(date.iso8601)

    expect(response).to redirect_to(new_user_session_path)
  end

  describe "signed in" do
    before do
      create(:cabin)
      sign_in create(:user)
    end

    it "shows the course of the day and the details" do
      get weather_day_path(create(:weather_day, :detailed, date:))

      expect(response.body).to include("Priebeh dňa", "21:00", "🌙", "3° / -5°", "1,3 mm", "12 km/h", "32 km/h", "7:38 – 15:57", "open-meteo.com")
      expect(response.body).not_to include("Sneh<", "Späť na pobyt")
    end

    it "shows only the basics of a forecast without details" do
      get weather_day_path(create(:weather_day, date:))

      expect(response.body).to include("Zamračené")
      expect(response.body).not_to include("Priebeh dňa", "Pocitovo")
    end

    it "leads back to the stay" do
      stay = create(:reservation, check_in: date, check_out: date + 1)
      get weather_day_path(create(:weather_day, date:), stay: stay.id)

      expect(response.parsed_body.at_css("a[href='#{reservation_path(stay)}']").text).to include("Späť na pobyt")
    end

    it "does not know other days" do
      [ date.iso8601, "zajtra" ].each do |value|
        sign_in create(:user)
        get weather_day_path(value)
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
