require "rails_helper"

RSpec.describe "Profile menu" do
  before do
    create(:cabin)
    sign_in create(:user)
  end

  it "stays beside the open page on a computer" do
    visit profile_path
    expect(page).to have_field("Meno")

    click_link "Zmeniť heslo"
    expect(page).to have_field("Súčasné heslo")
    expect(page).to have_no_link("‹ Profil")
    expect(page).to have_css("[aria-current=page]", text: "Zmeniť heslo")
  end

  it "is a page of its own on a phone" do
    use_phone
    visit profile_path
    expect(page).to have_no_field("Meno")

    click_link "Moje údaje"
    expect(page).to have_field("Meno")
    expect(page).to have_no_link("Zmeniť heslo")
    click_link "‹ Profil"
    expect(page).to have_link("Zmeniť heslo")
  end
end
