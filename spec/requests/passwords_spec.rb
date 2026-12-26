require "rails_helper"

RSpec.describe "Changing the password", type: :request do
  let(:user) { create(:user, password: "heslo-na-chatu") }

  before { create(:cabin) }

  def log_in(session = self, password: "heslo-na-chatu", remember_me: "0")
    session.post user_session_path, params: { user: { email: user.email, password:, remember_me: } }
  end

  def change(current: "heslo-na-chatu", new: "nove-heslo-1", confirmation: new)
    patch password_path, params: { user: { current_password: current, password: new, password_confirmation: confirmation } }
  end

  it "needs a signed-in user" do
    change

    expect(response).to redirect_to(new_user_session_path)
  end

  it "keeps this device signed in and signs out the others" do
    other = ActionDispatch::Integration::Session.new(Rails.application)
    log_in(other)
    log_in
    get edit_password_path
    expect(response).to have_http_status(:ok)

    change

    expect(response).to redirect_to(profile_path)
    get profile_path
    expect(response).to have_http_status(:ok)
    other.get profile_path
    expect(other.response.location).to eq(new_user_session_url)
    expect(user.reload.valid_password?("nove-heslo-1")).to be(true)
  end

  it "tells the owner of the account by email" do
    log_in

    perform_enqueued_jobs { change }

    expect(ActionMailer::Base.deliveries.last).to have_attributes(to: [ user.email ], subject: "ChataHub – heslo bolo zmenené")
  end

  it "still remembers this device after the browser closes" do
    log_in(remember_me: "1")
    change

    cookies.delete("_chata_hub_session")
    get profile_path

    expect(response).to have_http_status(:ok)
  end

  it "does not start remembering a device" do
    log_in
    change

    cookies.delete("_chata_hub_session")
    get profile_path

    expect(response).to redirect_to(new_user_session_path)
  end

  it "changes nothing when something is wrong" do
    log_in

    { { current: "zle-heslo" } => "Súčasné heslo nie je správne",
      { current: "" } => "Súčasné heslo",
      { new: "" } => "Heslo",
      { new: "kratke" } => "Heslo",
      { confirmation: "ine-heslo-1" } => "Potvrdenie hesla" }.each do |values, message|
      change(**values)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.css("p[id$=_message].text-danger-ink").map(&:text)).to contain_exactly(start_with(message))
    end
    expect(user.reload.valid_password?("heslo-na-chatu")).to be(true)
  end

  it "stops guessing the current password" do
    log_in
    5.times { change(current: "zle-heslo") }

    change

    expect(response).to have_http_status(:too_many_requests)
    expect(response.body).to include("Príliš veľa pokusov.")
    expect(user.reload.valid_password?("heslo-na-chatu")).to be(true)
  end
end
