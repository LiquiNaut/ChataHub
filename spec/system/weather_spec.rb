require "rails_helper"

RSpec.describe "Weather in the stay detail", type: :system do
  let(:check_in) { Date.current + 3 }

  before do
    create(:reservation, check_in:, check_out: check_in + 7)
    (0..10).each { |days| create(:weather_day, date: Date.current + days) }
    sign_in create(:user)
  end

  it "scrolls the forecast, never the page" do
    [ -> { }, -> { use_phone } ].each do |screen|
      screen.call
      visit_calendar check_in.beginning_of_month
      pick check_in

      expect(page).to have_text("Počasie na chate")
      expect(page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")).to eq(0)
    end
  end
end
