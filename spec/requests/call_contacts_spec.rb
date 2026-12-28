require "rails_helper"

RSpec.describe "People to call", type: :request do
  let!(:cabin) { create(:cabin) }
  let(:params) { { call_contact: { name: "Dedko", phone: "0900 333 444" } } }

  it "is only for owners and admins" do
    contact = create(:call_contact, cabin:)
    sign_in create(:user)

    get call_contacts_path
    expect(response).to redirect_to(root_path)
    expect { post call_contacts_path, params: }.not_to change(CallContact, :count)
    expect { delete call_contact_path(contact) }.not_to change(CallContact, :count)
    get profile_path
    expect(response.body).not_to include(call_contacts_path)
  end

  it "lets an owner add and remove them" do
    sign_in create(:user, :owner)
    get call_contacts_path
    expect(response.body).to include("rezervovať sa dá bez volania")

    post(call_contacts_path, params:)
    expect(cabin.call_contacts.sole).to have_attributes(name: "Dedko", phone: "+421900333444")
    follow_redirect!
    expect(response.body).to include("Dedko", "+421 900 333 444")

    delete call_contact_path(cabin.call_contacts.sole)
    expect(cabin.call_contacts).to be_empty
  end

  it "explains a wrong, missing or repeated phone" do
    create(:call_contact, cabin:, phone: "+421900333444")
    sign_in create(:user, :owner)

    { "123" => "Telefón musí mať tvar", "+421 " => "Telefón musí byť vyplnený", "0900 333 444" => "Telefón už v zozname je" }.each do |phone, message|
      post call_contacts_path, params: { call_contact: { name: "Dedko", phone: } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(message)
    end
  end

  describe "booking" do
    let(:user) { create(:user, phone: nil) }
    let(:dates) { { check_in: Date.current + 3, check_out: Date.current + 5 } }

    def book(**attributes)
      post reservations_path, params: { reservation: { **dates, **attributes } }
    end

    before { create(:call_contact, cabin:) }

    it "needs the agreement, even without the form" do
      sign_in user

      expect { book }.not_to change(Reservation, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Telefonická dohoda chýba")
      expect { book(agreed: "0") }.not_to change(Reservation, :count)

      book(agreed: "1")
      expect(Reservation.sole.agreed_at).to be_present
      get reservation_path(Reservation.sole)
      expect(response.body).to include("Termín telefonicky dohodnutý")
    end

    it "asks neither for a block nor the person who would be called" do
      sign_in create(:user, :owner)
      expect { book(kind: "block") }.to change(Reservation.block, :count).by(1)

      sign_in create(:user, phone: CallContact.sole.phone)
      expect { book(check_in: Date.current + 10, check_out: Date.current + 12) }.to change(Reservation.stay, :count).by(1)
      expect(Reservation.stay.sole.agreed_at).to be_nil
    end

    it "keeps older stays valid" do
      stay = create(:reservation, cabin:, user:, agreed: true)
      stay.update_column(:agreed_at, nil)

      expect(Reservation.find(stay.id)).to be_valid
      expect { Reservation.find(stay.id).cancel! }.not_to raise_error
    end
  end
end
