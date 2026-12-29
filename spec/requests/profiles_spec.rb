require "rails_helper"

RSpec.describe "Profile", type: :request do
  it "redirects a signed-out visitor to the login page" do
    get profile_path

    expect(response).to redirect_to(new_user_session_path)
  end

  it "shows the user's details and a sign-out button" do
    user = create(:user, :owner, name: "Jana", email: "jana@example.com")
    sign_in user

    get profile_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Jana", "jana@example.com", "Majiteľ", "Odhlásiť sa")
  end

  it "shows the management only to those who may use it" do
    { member: [], owner: [ "Pozvať člena", "Prehľad platieb" ], admin: [ "Pozvať člena", "Prehľad platieb", "Chyby v aplikácii" ] }.each do |role, links|
      sign_in create(:user, role:)
      get profile_path
      expect([ "Správa chaty", "Pozvať člena", "Prehľad platieb", "Chyby v aplikácii" ].select { |text| response.body.include?(text) })
        .to eq(links.any? ? [ "Správa chaty", *links ] : [])
    end
  end

  it "marks the open page in the menu" do
    create(:cabin)
    sign_in create(:user, :admin)

    { profile_path => "Moje údaje", edit_profile_path => "Moje údaje", edit_password_path => "Zmeniť heslo",
      calendar_token_path => "Kalendár v telefóne", install_guide_path => "Na ploche telefónu", contacts_path => "Kontakty", guide_sections_path => "O chate",
      new_user_invitation_path => "Pozvať člena", accounts_path => "Ľudia a prístup",
      call_contacts_path => "Komu volať", payment_overview_path => "Prehľad platieb", errors_path => "Chyby v aplikácii" }.each do |path, title|
      get path
      expect(response.parsed_body.css("nav[aria-label=Profil] [aria-current=page]").map { |link| link.text.squish }).to match([ start_with(title) ]), path
      expect(response.parsed_body.css("h1").map(&:text)).to include(title), path
    end
  end

  it "needs a signed-in user for the install guide" do
    get install_guide_path

    expect(response).to redirect_to(new_user_session_path)
  end

  it "shows the released version only to signed-in users" do
    version = "v#{Rails.root.join("VERSION").read.strip}"

    get new_user_session_path
    expect(response.body).not_to include(version)

    sign_in create(:user)
    get profile_path
    expect(response.parsed_body.at_css("header").text).to include(version)
    expect(response.parsed_body.at_css("main").text).to include("ChataHub #{version}")
  end

  describe "editing" do
    let(:user) { create(:user, name: "Jana", email: "jana@example.com", phone: nil) }

    it "needs a signed-in user" do
      patch profile_path, params: { user: { name: "Eva" } }

      expect(response).to redirect_to(new_user_session_path)
    end

    it "prefills the prefix, which alone means no phone" do
      sign_in user
      get edit_profile_path
      expect(response.parsed_body.at_css("#user_phone")["value"]).to eq("+421 ")

      patch profile_path, params: { user: { name: "Jana", phone: "+421 " } }
      expect(response).to redirect_to(profile_path)
      expect(user.reload.phone).to be_nil
    end

    it "changes the name and phone" do
      sign_in user
      get edit_profile_path
      expect(response.parsed_body.at_css("#user_name")["value"]).to eq("Jana")
      email = response.parsed_body.at_css("#profile-email")
      expect(email.to_h).to include("value" => "jana@example.com", "readonly" => "")
      expect(email["name"]).to be_nil

      patch profile_path, params: { user: { name: "Jana Nováková", phone: "0042 1901 234 567" } }

      expect(response).to redirect_to(profile_path)
      expect(user.reload).to have_attributes(name: "Jana Nováková", phone: "+421901234567")
    end

    it "explains invalid values and keeps the old ones" do
      sign_in user

      patch profile_path, params: { user: { name: "", phone: "123" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.css("[aria-invalid=true]").size).to eq(2)
      expect(response.body).not_to include("field_with_errors")
      expect(user.reload).to have_attributes(name: "Jana", phone: nil)
    end

    it "ignores the email and role" do
      sign_in user

      patch profile_path, params: { user: { name: "Jana", email: "ina@example.com", role: "admin" } }

      expect(user.reload).to have_attributes(email: "jana@example.com", role: "member")
    end
  end
end
