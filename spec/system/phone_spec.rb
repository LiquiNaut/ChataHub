require "rails_helper"

RSpec.describe "Phone number field" do
  let(:user) { create(:user, phone: nil) }

  before do
    create(:cabin)
    sign_in user
    visit edit_profile_path
    wait_for_controller "phone"
  end

  def field = find_field("Telefón")

  def retype(text)
    field.send_keys([ :control, "a" ], :backspace, text)
  end

  it "groups the digits and lets nothing else in" do
    expect(field.value).to eq("+421 ")

    field.send_keys(:end, "9o1-2345678999")
    expect(field.value).to eq("+421 912 345 678")

    retype "0901234567"
    expect(field.value).to eq("+421 901 234 567")
    retype "00420601234567"
    expect(field.value).to eq("+420 601 234 567")
    retype "+4366012345678901234"
    expect(field.value).to eq("+436601234567890")
  end

  it "keeps the cursor in place when a digit is corrected" do
    retype "+421901234567"
    field.send_keys(:home, *[ :right ] * 7, :backspace, "1")
    expect(field.value).to eq("+421 911 234 567")
    field.send_keys "8"
    expect(field.value).to eq("+421 918 123 456")

    click_button "Uložiť údaje"
    expect(page).to have_text("Údaje sú uložené.")
    expect(field.value).to eq("+421 918 123 456")
    expect(user.reload.phone).to eq("+421918123456")
  end

  it "can be left empty and explains a short number" do
    field.send_keys(:end, "901")
    click_button "Uložiť údaje"
    expect(page).to have_text("Telefón musí mať tvar +421 901 234 567")

    retype ""
    click_button "Uložiť údaje"
    expect(page).to have_text("Údaje sú uložené.")
    expect(user.reload.phone).to be_nil
  end
end
