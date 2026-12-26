require "rails_helper"

RSpec.describe "Board", type: :request do
  let(:member) { create(:user, name: "Eva Kováčová") }
  let(:owner) { create(:user, :owner, name: "Peter Novák") }

  before { create(:cabin) }

  it "needs a signed-in user" do
    get board_path
    expect(response).to redirect_to(new_user_session_path)

    post notes_path, params: { note: { body: "Ahoj" } }
    expect(Note.count).to eq(0)
  end

  it "shows everybody's notes and supplies" do
    create(:note, user: owner, body: "Vypnite istič", pinned: true)
    create(:note, user: member, body: "<b>Drevo</b>")
    create(:supply_item, user: owner, name: "Soľ")
    create(:supply_item, user: member, name: "Olej", done: true)
    sign_in member

    get board_path

    expect(response.body).to include("Vypnite istič", "Pripnuté", "majiteľ", "Soľ", "Peter", "Olej", "&lt;b&gt;Drevo")
    expect(response.parsed_body.css("article form[action^='/notes']").size).to eq(1)
  end

  it "says when it is empty" do
    sign_in member
    get board_path

    expect(response.body).to include("Napíš prvú poznámku", "Nič nechýba")
  end

  describe "notes" do
    it "adds a note, a member cannot pin it" do
      sign_in member
      post notes_path, params: { note: { body: " Došlo drevo ", pinned: "1" } }

      expect(response).to redirect_to(board_path)
      expect(Note.sole).to have_attributes(body: "Došlo drevo", user: member, pinned: false)
    end

    it "keeps the page and explains an empty note" do
      sign_in member
      post notes_path, params: { note: { body: "  " } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.at_css("#note_body_message").text).to include("Text poznámky")
    end

    it "lets only an owner pin and unpin" do
      note = create(:note, user: member)
      sign_in member
      patch note_path(note), params: { note: { pinned: true } }
      expect(note.reload).not_to be_pinned

      sign_in owner
      patch note_path(note), params: { note: { pinned: true, body: "Zmenené" } }
      expect(note.reload).to have_attributes(pinned: true, body: "Došlo drevo pri krbe.")
      patch note_path(note), params: { note: { pinned: false } }
      expect(note.reload).not_to be_pinned
    end

    it "lets the author and an owner delete, nobody else" do
      note = create(:note, user: owner)
      mine = create(:note, user: member)
      sign_in member
      delete note_path(note)
      delete note_path(mine)

      expect(Note.all).to eq([ note ])
    end

    it "goes back to the board when the note is already gone" do
      sign_in owner
      delete note_path(0)

      expect(response).to redirect_to(board_path)
    end
  end

  describe "supplies" do
    before { sign_in member }

    it "adds an item, anyone ticks and unticks it" do
      post supply_items_path, params: { supply_item: { name: " Toaletný  papier ", done: "1" } }
      item = SupplyItem.sole
      expect(item).to have_attributes(name: "Toaletný papier", user: member, done: false)

      sign_in owner
      patch supply_item_path(item), params: { supply_item: { done: true } }
      expect(item.reload).to be_done
      patch supply_item_path(item), params: { supply_item: { done: false, name: "Iné" } }
      expect(item.reload).to have_attributes(done: false, name: "Toaletný papier")
    end

    it "refuses a blank tick" do
      item = create(:supply_item, user: member)

      patch supply_item_path(item), params: { supply_item: { done: "" } }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "explains an empty item" do
      post supply_items_path, params: { supply_item: { name: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.at_css("#supply_item_name_message").text).to include("Názov položky")
    end

    it "deletes only own items" do
      other = create(:supply_item, user: owner)
      delete supply_item_path(create(:supply_item, user: member))
      delete supply_item_path(other)

      expect(SupplyItem.all).to eq([ other ])
    end
  end

  it "shows notes above the calendar" do
    create(:note, user: owner, body: "Vypnite istič")
    sign_in member

    get root_path

    expect(response.parsed_body.at_css("section[aria-labelledby=highlights-title]").text).to include("Vypnite istič", "Peter Novák")
  end
end
