require "rails_helper"

RSpec.describe "Theme menu" do
  it "changes the theme and goes back to the system one" do
    create(:cabin)
    sign_in create(:user)
    visit profile_path
    wait_for_controller "theme"
    expect(page).to have_no_text("Tmavý")

    click_button "Vzhľad"
    expect(page).to have_css("[role=radio][aria-checked=true]", text: "Systém")
    find("[role=radio]", text: "Tmavý").click
    expect(page).to have_css("html[data-theme=dark]")
    expect(page).to have_no_text("Tmavý")

    page.refresh
    wait_for_controller "theme"
    expect(page).to have_css("html[data-theme=dark]")
    click_button "Vzhľad"
    find("[role=radio]", text: "Systém").click
    expect(page).to have_no_css("html[data-theme]")
  end
end
