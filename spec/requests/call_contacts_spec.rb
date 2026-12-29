require "rails_helper"

RSpec.describe "People to call", type: :request do
  let!(:cabin) { create(:cabin) }

  it "are listed only for owners and admins" do
    create(:call_contact, cabin:, name: "Dedko", phone: "0900 333 444")
    sign_in create(:user)
    get call_contacts_path
    expect(response).to redirect_to(root_path)
    get profile_path
    expect(response.body).not_to include(call_contacts_path)

    sign_in create(:user, :owner)
    get call_contacts_path
    expect(response.body).to include("Dedko", "+421 900 333 444")
  end

  it "warns owners when nobody is listed" do
    sign_in create(:user, :owner)
    get call_contacts_path

    expect(response.body).to include("rezervovať sa dá bez volania")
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
