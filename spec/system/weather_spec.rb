require "rails_helper"

RSpec.describe "Weather on the calendar", type: :system do
  let(:check_in) { Date.current + 3 }

  before do
    create(:reservation, check_in:, check_out: check_in + 7)
    (0..10).each { |days| create(:weather_day, date: Date.current + days) }
    sign_in create(:user)
  end

  # Capybara's own input event does not bubble
  def change_date(label, date)
    fill_in label, with: date
    find_field(label).execute_script("this.dispatchEvent(new Event('input', { bubbles: true }))")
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

  it "follows the dates picked for a new stay" do
    first = Date.current + 11
    (11..13).each { |days| create(:weather_day, date: Date.current + days) }
    visit new_reservation_path(check_in: first, check_out: first + 1)
    wait_for_controller "stay-price"
    expect(page).to have_css("li[data-day]", count: 2)

    change_date "Odchod", first + 2
    expect(page).to have_css("li[data-day]", count: 3)
    change_date "Príchod", first + 30
    expect(page).to have_no_css("li[data-day]")
  end

  it "opens a day beside the calendar and from the bottom on a phone" do
    day = create(:weather_day, :detailed, date: Date.current + 12)
    WeatherDay.find_by!(date: Date.current + 1).update!(details: day.details)
    [ -> { }, -> { use_phone } ].each do |screen|
      screen.call
      visit_calendar check_in.beginning_of_month
      find("a[href='#{weather_day_path((Date.current + 1).iso8601)}']").click

      expect(page).to have_css("dialog[open] h2", text: "Počasie na chate")
      expect(page).to have_css("dialog[open]", text: "Priebeh dňa")
      expect(page).to have_css("a[data-open]", count: 1)
      click_button "Zavrieť detail"
      expect(page).to have_no_css("dialog[open]")
    end
  end

  it "goes from a stay to a day and back" do
    visit_calendar check_in.beginning_of_month
    pick check_in
    expect(page).to have_css("dialog[open] h2", text: "Rezervácia")
    find("dialog a[href^='#{weather_day_path(check_in.iso8601)}']").click
    expect(page).to have_css("dialog[open] h2", text: "Počasie na chate")

    click_link "Späť na pobyt"
    expect(page).to have_css("dialog[open] h2", text: "Rezervácia")
  end

  it "ends all columns in one line" do
    [ 0, 6 ].each do |stays|
      stays.times { |i| create(:reservation, check_in: check_in + 40 + i, check_out: check_in + 41 + i) }
      visit_calendar (check_in + 40).beginning_of_month
      bottoms = page.evaluate_script(<<~JS)
        [ "#stays-title", "[data-stay-picker-target=month]", "aside a[href='/photos']" ].map((css) => {
          const part = document.querySelector(css)
          return Math.round((part.closest("section") || part).getBoundingClientRect().bottom)
        })
      JS
      expect(bottoms.uniq.size).to eq(1), bottoms.inspect
    end
  end

  it "marks the days of the open stay" do
    visit_calendar check_in.beginning_of_month
    pick check_in
    expect(page).to have_css("[data-date='#{check_in.iso8601}'][data-open]")
    expect(page).to have_css("a[data-open]", count: 1)

    click_button "Zavrieť detail"
    expect(page).to have_no_css("[data-open]")
  end
end
