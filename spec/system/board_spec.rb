require "rails_helper"

RSpec.describe "Board" do
  let(:user) { create(:user) }

  before do
    create(:cabin)
    sign_in user
  end

  it "adds and ticks supplies in place" do
    create(:supply_item, name: "Káva")
    visit board_path
    page.execute_script("window.samePage = true")

    fill_in "Nová položka", with: "Soľ\n"
    expect(page).to have_css("[role=checkbox]", text: "Soľ")
    expect(page).to have_field("Nová položka", with: "", focused: true)

    find("[role=checkbox]", text: "Káva").click
    expect(page).to have_css("[role=checkbox][aria-checked=true]:focus", text: "Káva")
    expect(all("[role=checkbox]").map { |row| row[:"aria-checked"] }).to eq(%w[false true])

    click_button "Vymazať: Soľ"
    expect(page).to have_no_text("Soľ")
    expect(page.evaluate_script("window.samePage")).to be(true)
  end

  it "has tabs on a phone" do
    create(:note, body: "Došlo drevo")
    create(:supply_item, name: "Káva")
    use_phone
    visit board_path
    expect(page).to have_text("Došlo drevo")
    expect(page).to have_no_text("Káva")

    click_link "Zásoby"
    expect(page).to have_no_text("Došlo drevo")
    find("[role=checkbox]", text: "Káva").click

    expect(page).to have_css("[role=checkbox][aria-checked=true]", text: "Káva")
    expect(page).to have_no_text("Došlo drevo")
  end

  it "writes a note in a dialog and shows it under the pinned one" do
    create(:note, body: "Vypnite istič", pinned: true, created_at: 2.days.ago)
    create(:note, body: "Staré drevo", created_at: 1.day.ago)
    [ -> { }, -> { use_phone } ].each_with_index do |screen, i|
      screen.call
      visit board_path
      wait_for_controller "dialog"
      expect(page).to have_no_field("Text pre rodinu")

      click_button "+ Nová poznámka"
      expect(page).to have_field("Text pre rodinu", focused: true)
      fill_in "Text pre rodinu", with: "Nové drevo #{i}"
      click_button "Zavrieť"
      expect(page).to have_no_css("dialog[open]")
      click_button "+ Nová poznámka"
      expect(page).to have_field("Text pre rodinu", with: "Nové drevo #{i}")

      click_button "Pridať poznámku"
      expect(page).to have_text("Poznámka je na nástenke.")
      expect(page).to have_no_css("dialog[open]")
      expect(all("article p").map(&:text).first(2)).to eq([ "Vypnite istič", "Nové drevo #{i}" ])
    end
  end

  it "keeps the dialog open with the error" do
    visit board_path
    wait_for_controller "dialog"
    click_button "+ Nová poznámka"
    # Spaces pass the browser's own check
    fill_in "Text pre rodinu", with: "   "
    click_button "Pridať poznámku"

    expect(page).to have_css("dialog[open] #note_body_message")
    fill_in "Text pre rodinu", with: "Došlo drevo"
    click_button "Pridať poznámku"
    expect(page).to have_css("article", text: "Došlo drevo")
  end

  it "asks before deleting a note" do
    create(:note, user:, body: "Došlo drevo")
    visit board_path

    click_button "Vymazať"
    within("#confirm-dialog") { click_button "Vymazať" }

    expect(page).to have_text("Poznámka je vymazaná.")
    expect(page).to have_no_text("Došlo drevo")
  end
end
