require "rails_helper"

RSpec.describe "Calendar feed address" do
  it "is made, copied and replaced" do
    create(:cabin)
    user = create(:user)
    sign_in user
    visit profile_path

    find("summary", text: "Kalendár v telefóne").click
    click_button "Vytvoriť adresu"
    address = find_field("Tvoja tajná adresa").value
    expect(address).to end_with("/calendar_feed.ics?token=#{user.reload.calendar_token}")
    wait_for_controller "copy"
    click_button "Kopírovať"
    expect(page).to have_text("Skopírované.")

    click_button "Vytvoriť novú adresu"
    within("#confirm-dialog") { click_button "Vytvoriť" }

    expect(page).to have_no_field("Tvoja tajná adresa", with: address)
    expect(find_field("Tvoja tajná adresa").value).to end_with("token=#{user.reload.calendar_token}")
  end
end
