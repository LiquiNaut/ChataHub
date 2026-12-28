require "rails_helper"

RSpec.describe "Booking from the calendar" do
  let!(:cabin) { create(:cabin) }
  let(:user) { create(:user) }
  let(:month) { Date.current.beginning_of_month >> 2 }
  let(:check_in) { month + 9 }
  let(:check_out) { month + 12 }

  before { sign_in user }

  it "books a stay in the side panel" do
    create(:user, name: "Jana Nováková")
    visit_calendar month

    pick check_in
    expect(page).to have_text("Teraz vyber deň odchodu.")
    pick check_out

    within "#booking" do
      expect(page).to have_text("7,50 €")
      find("label", text: "Jana Nováková").click
      click_button "Viac hostí"
      expect(page).to have_text("3 noci × 3 osoby")
      expect(page).to have_text("22,50 €")
      click_button "Rezervovať"
    end

    expect(page).to have_text("Rezervácia je potvrdená.")
    expect(page).to have_current_path(reservations_path)
    expect(user.reservations.sole).to have_attributes(check_in:, check_out:, persons: 3)
  end

  it "keeps the panel open with an error when the dates are taken meanwhile" do
    # Too fast for the live calendar
    allow(CalendarSignal).to receive(:broadcast)
    visit_calendar month
    pick check_in
    pick check_out
    expect(page).to have_button("Rezervovať")
    create(:reservation, cabin:, check_in:, check_out:)

    click_button "Rezervovať"

    expect(page).to have_css("#booking", text: "Termín je už obsadený")
    expect(user.reservations).to be_empty
  end

  it "asks for a phone agreement and again for other dates" do
    create(:call_contact)
    visit_calendar month
    pick check_in
    pick check_out
    expect(page).to have_link("+421 900 111 222")
    check "Termín mám telefonicky dohodnutý"
    pick check_in + 1
    pick check_out

    click_button "Rezervovať"
    expect(page).to have_unchecked_field("Termín mám telefonicky dohodnutý")
    expect(user.reservations).to be_empty

    check "Termín mám telefonicky dohodnutý"
    click_button "Rezervovať"
    expect(page).to have_text("Rezervácia je potvrdená.")
    expect(user.reservations.sole.agreed_at).to be_present
  end

  it "asks for no agreement when an owner blocks dates" do
    create(:call_contact)
    sign_in create(:user, :owner)
    visit_calendar month
    pick check_in
    pick check_out
    find("label", text: "Blokovať termín").click
    expect(page).to have_no_link("+421 900 111 222")

    click_button "Zablokovať termín"
    expect(page).to have_text("Termín je zablokovaný.")
  end

  it "clears the selection with a click outside" do
    visit_calendar month
    pick check_in
    pick check_out
    expect(page).to have_css("[aria-pressed=true]", count: 3)

    page.driver.browser.action.move_to_location(5, 5).click.perform

    expect(page).to have_no_css("[aria-pressed=true]")
  end

  it "continues to a prefilled form on a phone" do
    use_phone
    visit_calendar month
    expect(page).to have_no_link("Pokračovať")

    pick check_in
    pick check_out
    click_link "Pokračovať"

    expect(page).to have_field("Príchod", with: check_in.iso8601)
    expect(page).to have_field("Odchod", with: check_out.iso8601)
    expect(page).to have_text("7,50 €")
  end
end
