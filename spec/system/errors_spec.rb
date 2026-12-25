require "rails_helper"

RSpec.describe "Resolving errors" do
  it "resolves the selected ones, or all at once" do
    %w[Prvá Druhá Tretia].each { |message| Rails.error.report(StandardError.new(message), handled: false) }
    sign_in create(:user, :admin)
    visit errors_path
    wait_for_controller "selection"
    expect(page).to have_no_button("Vyriešiť")

    find("li", text: "Druhá").find("input").check
    expect(page).to have_text("Vybrané: 1")
    click_button "Vyriešiť"
    expect(page).to have_text("Označené ako vyriešené: 1.")
    expect(page).to have_no_text("Druhá")

    check "Vybrať všetky"
    expect(page).to have_text("Vybrané: 2")
    click_button "Vyriešiť"
    expect(page).to have_text("Všetko funguje")
  end
end
