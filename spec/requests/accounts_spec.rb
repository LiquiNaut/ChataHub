require "rails_helper"

RSpec.describe "Accounts", type: :request do
  let(:admin) { create(:user, :admin) }
  let(:user) { create(:user, name: "Eva Kováčová", email: "eva@example.com") }

  before { create(:cabin) }

  def log_in(password: "heslo-na-chatu", session: self)
    session.post user_session_path, params: { user: { email: user.email, password:, remember_me: "1" } }
  end

  it "is only for admins" do
    sign_in create(:user, :owner)

    get accounts_path
    expect(response).to redirect_to(root_path)
    patch revoke_access_account_path(user)
    expect(user.reload).not_to be_access_revoked
    get profile_path
    expect(response.body).not_to include(accounts_path)
  end

  it "lists everybody, no button beside yourself" do
    user
    User.invite!({ email: "teta@example.com", name: "Teta Anka" }, admin)
    sign_in admin

    get accounts_path

    page = response.parsed_body
    expect(page.at_css("#user_#{user.id}").text).to include("Eva Kováčová", "eva@example.com", "Odobrať prístup")
    expect(page.at_css("#user_#{admin.id}").text).to include("To si ty")
    expect(page.at_css("#user_#{admin.id} form")).to be_nil
    expect(page.at_css("#user_#{User.last.id}").text).to include("Pozvánka čaká")
  end

  it "never takes away your own access" do
    sign_in admin

    patch revoke_access_account_path(admin)

    expect(admin.reload).not_to be_access_revoked
  end

  describe "taking access away" do
    def revoke
      other = ActionDispatch::Integration::Session.new(Rails.application)
      other.post user_session_path, params: { user: { email: admin.email, password: "heslo-na-chatu" } }
      other.patch revoke_access_account_path(user)
      user.reload
    end

    it "signs out at once, also a remembered device" do
      log_in
      get profile_path
      expect(response).to have_http_status(:ok)

      revoke
      get profile_path
      expect(response).to redirect_to(new_user_session_path)
      cookies.delete("_chata_hub_session")
      get profile_path
      expect(response).to redirect_to(new_user_session_path)
    end

    it "refuses the old password and sends no emails" do
      stay = create(:reservation, user:)
      user.reset_calendar_token!
      token = user.calendar_token
      expect { revoke }.not_to have_enqueued_job(MailDeliveryJob)

      log_in
      expect(response).to have_http_status(:unprocessable_content)
      get calendar_feed_path(token:)
      expect(response).to have_http_status(:not_found)
      expect { post user_password_path, params: { user: { email: user.email } } }.not_to have_enqueued_job(MailDeliveryJob)
      expect { StayMailer.upcoming(stay, user).deliver_now }.not_to change { ActionMailer::Base.deliveries.size }
      expect { PaymentMailer.due(stay.reload).deliver_now }.not_to change { ActionMailer::Base.deliveries.size }
      expect(stay.reload).to be_confirmed
    end

    it "explains it to somebody who still has a reset link" do
      token = user.send_reset_password_instructions
      revoke
      user.update_columns(reset_password_token: Devise.token_generator.digest(User, :reset_password_token, token), reset_password_sent_at: Time.current)

      put user_password_path, params: { user: { reset_password_token: token, password: "nove-heslo-1", password_confirmation: "nove-heslo-1" } }
      get profile_path

      expect(response).to redirect_to(new_user_session_path)
      log_in(password: "nove-heslo-1")
      follow_redirect! if response.redirect?
      expect(response.body).to include("Tvoj účet nemá prístup. Ozvi sa správcovi chaty.")
    end

    it "is not offered as a companion any more" do
      revoke
      sign_in create(:user)

      get new_reservation_path
      expect(response.body).not_to include("Eva Kováčová")

      stay = { check_in: Date.current + 5, check_out: Date.current + 7, companion_ids: [ user.id ] }
      expect { post reservations_path, params: { reservation: stay } }.not_to change(Reservation, :count)
      expect(response.body).to include("kto už nemá prístup")
    end

    it "stops a waiting invitation, an owner cannot renew it" do
      invited = User.invite!({ email: "teta@example.com", name: "Teta Anka" }, admin)
      token = invited.raw_invitation_token
      invited.revoke_access!

      put user_invitation_path, params: { user: { invitation_token: token, name: "Teta", password: "nove-heslo-1", password_confirmation: "nove-heslo-1" } }
      get profile_path
      expect(response).to redirect_to(new_user_session_path)

      other = User.invite!({ email: "ujo@example.com", name: "Ujo" }, admin).tap(&:revoke_access!)
      sign_in create(:user, :owner)
      expect { post user_invitation_path, params: { user: { email: other.email, name: "Ujo" } } }.not_to have_enqueued_job(MailDeliveryJob)
      expect(flash[:alert]).to eq("Na toto nemáš oprávnenie.")
    end
  end

  describe "giving it back" do
    before { user.revoke_access! }

    it "sends a link for a new password, the old one stays dead" do
      sign_in admin

      expect { perform_enqueued_jobs { patch restore_access_account_path(user) } }.to change { ActionMailer::Base.deliveries.size }.by(1)

      expect(ActionMailer::Base.deliveries.last).to have_attributes(to: [ user.email ], subject: "ChataHub – zmena hesla")
      expect(user.reload).to be_active_for_authentication
      expect(user.valid_password?("heslo-na-chatu")).to be(false)
    end

    it "sends nothing twice" do
      sign_in admin
      patch restore_access_account_path(user)

      expect { patch restore_access_account_path(user) }.not_to have_enqueued_job(MailDeliveryJob)
    end
  end
end
