require "rails_helper"

RSpec.describe "Calendar", type: :request do
  let!(:cabin) { create(:cabin, price_per_person_night_cents: 250) }
  let(:user) { create(:user, name: "Boris Gašparovič") }

  it "redirects a signed-out visitor to the login page" do
    get root_path

    expect(response).to redirect_to(new_user_session_path)
  end

  describe "signed in" do
    before { sign_in user }

    it "is the home page and shows the current month" do
      travel_to(Date.new(2027, 1, 10)) { get root_path }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Január 2027", 'data-date="2027-01-31"', 'id="calendar"')
    end

    it "links taken days to the detail, past ones too" do
      stay = create(:reservation, cabin: cabin, check_in: Date.new(2027, 1, 5), check_out: Date.new(2027, 1, 7))

      travel_to(Date.new(2027, 1, 10)) { get root_path }

      page = Capybara.string(response.body)
      expect(page).to have_css("button[data-date='2027-01-05'][data-stay-url='#{reservation_path(stay)}']:not([disabled])")
      expect(page).to have_css("a[href='#{reservation_path(stay)}'][data-turbo-frame=stay]")
      expect(page).to have_css("turbo-frame#booking[loading=lazy]", visible: :all)
    end

    it "shows another month" do
      get calendar_path(month: "2027-03")

      expect(response.body).to include("Marec 2027", "month=2027-02", "month=2027-04")
    end

    it "falls back to the current month for a bad month" do
      travel_to(Date.new(2027, 1, 10)) { get calendar_path(month: "2027-13") }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Január 2027")
    end

    it "shows who has the dates, to everyone" do
      jana = create(:user, name: "Jana Nováková")
      create(:reservation, user: jana, cabin: cabin, check_in: Date.new(2027, 1, 20), check_out: Date.new(2027, 1, 23))
      create(:reservation, user: user, cabin: cabin, check_in: Date.new(2027, 1, 25), check_out: Date.new(2027, 1, 26))

      travel_to(Date.new(2027, 1, 10)) { get root_path }

      expect(response.body).to include("Jana Nováková", "JN", "obsadené – Jana Nováková", "tvoja rezervácia", "20. – 23. 1. 2027")
      expect(response.body).to include("2027-01-20", "2027-01-22")
    end

    it "counts everyone who is going" do
      [ 20, 25 ].each do |day|
        create(:reservation, cabin: cabin, companions: create_list(:user, 2), extra_guests_count: 2,
                             check_in: Date.new(2027, 1, day), check_out: Date.new(2027, 1, day + 2))
      end

      travel_to(Date.new(2027, 1, 10)) { get root_path }

      expect(response.body).to include("2 noci · 5 osôb")
    end

    it "shows a stay's note to everyone" do
      create(:reservation, cabin: cabin, note: "Berieme psa", check_in: Date.new(2027, 1, 20), check_out: Date.new(2027, 1, 22))

      travel_to(Date.new(2027, 1, 10)) { get root_path }

      expect(response.body).to include("Berieme psa")
    end

    it "shows blocked dates as unavailable, even to who blocked them" do
      user.update!(role: :owner)
      create(:reservation, :block, user: user, cabin: cabin, note: "Oprava strechy",
                                   check_in: Date.new(2027, 1, 20), check_out: Date.new(2027, 1, 22))

      travel_to(Date.new(2027, 1, 10)) { get root_path }

      expect(response.body).to include("20. 1. 2027, nedostupné – Oprava strechy", "Oprava strechy")
      expect(response.body).not_to include("tvoja rezervácia", "0 osôb")
    end

    it "asks for a full page when a panel lands on it" do
      reload = 'name="turbo-visit-control" content="reload"'

      get calendar_path, headers: { "Turbo-Frame" => "booking" }
      expect(response.body).to include(reload)

      get calendar_path, headers: { "Turbo-Frame" => "calendar" }
      expect(response.body).not_to include(reload)
    end

    it "leaves out cancelled stays" do
      create(:reservation, cabin: cabin, check_in: Date.new(2027, 1, 20), check_out: Date.new(2027, 1, 23), status: :cancelled)

      travel_to(Date.new(2027, 1, 10)) { get root_path }

      expect(response.body).to include("V tomto mesiaci je chata voľná.")
    end

    it "disables past days" do
      travel_to(Date.new(2027, 1, 10)) { get root_path }

      expect(response.body).to match(/disabled="disabled"[^>]*data-date="2027-01-09"/)
      expect(response.body).not_to match(/disabled="disabled"[^>]*data-date="2027-01-10"/)
    end

    it "shows the forecast for a week with its source" do
      travel_to(Date.new(2027, 1, 10)) do
        [ 95, 73, 3, 3, 3, 3, 3, 0, 45 ].each_with_index { |code, i| create(:weather_day, date: Date.yesterday + i, code:) }
        get root_path
      end

      expect(response.body).to include("Počasie na chate", "Dnes", "Sneženie", "Jasno", "https://open-meteo.com/")
      expect(response.body).not_to include("Búrka", "Hmla")
    end

    it "folds the course and details into the day" do
      create(:weather_day, :detailed, date: Date.current + 2)
      get root_path

      expect(response.parsed_body.at_css("details").text).to include("21:00", "🌙", "3° / -5°", "1,3 mm", "12 km/h", "32 km/h", "7:38 – 15:57")
      expect(response.parsed_body.at_css("details").text).not_to include("Sneh")
    end

    it "shows only the basics of a day without details" do
      create(:weather_day, date: Date.current + 2)
      get root_path

      expect(response.parsed_body.at_css("details").text).to include("Zamračené")
      expect(response.parsed_body.at_css("details").text).not_to include("Pocitovo", ":00")
    end
  end
end
