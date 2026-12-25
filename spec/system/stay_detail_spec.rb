require "rails_helper"

RSpec.describe "Stay detail in the calendar" do
  let!(:cabin) { create(:cabin) }
  let(:month) { Date.current.beginning_of_month >> 2 }
  let(:check_in) { month + 9 }

  def reserve(user, **)
    create(:reservation, user:, cabin:, check_in:, check_out: check_in + 3, **)
  end

  it "cancels a stay only after confirming" do
    user = create(:user)
    reservation = reserve(user)
    sign_in user
    visit_calendar month

    pick check_in
    within("dialog", text: "Rezervácia") { click_button "Zrušiť" }
    within("#confirm-dialog") do
      expect(page).to have_text("Zrušiť rezerváciu?")
      click_button "Späť"
    end
    expect(page).to have_no_css("#confirm-dialog")
    expect(reservation.reload).to be_confirmed

    within("dialog", text: "Rezervácia") { click_button "Zrušiť" }
    within("#confirm-dialog") { click_button "Zrušiť rezerváciu" }

    expect(page).to have_text("Rezervácia je zrušená.")
    expect(reservation.reload).to be_cancelled
  end

  it "gives way to a new selection" do
    reserve(create(:user, name: "Jana Nováková"), note: "Berieme psa")
    sign_in create(:user)
    visit_calendar month

    pick check_in
    expect(page).to have_css("dialog", text: "Berieme psa")

    pick month + 19
    expect(page).to have_no_css("dialog")
    expect(page).to have_text("Teraz vyber deň odchodu.")
  end

  it "lets an owner block dates and unblock them" do
    sign_in create(:user, :owner)
    visit_calendar month
    pick check_in
    pick check_in + 3

    within "#booking" do
      find("label", text: "Blokovať termín").click
      expect(page).to have_no_text("Kto ide s tebou")
      fill_in "Dôvod", with: "Oprava strechy"
      click_button "Zablokovať termín"
    end

    expect(page).to have_text("Termín je zablokovaný.")
    wait_for_controller "stay-picker"
    pick check_in
    expect(page).to have_css("dialog", text: "Oprava strechy")

    click_button "Zrušiť blokovanie"
    within("#confirm-dialog") { click_button "Zrušiť blokovanie" }

    expect(page).to have_text("Blokovanie je zrušené.")
    expect(Reservation.sole).to be_cancelled
  end
end
