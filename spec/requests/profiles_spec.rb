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

  it "shows the released version only to signed-in users" do
    version = "v#{Rails.root.join("VERSION").read.strip}"

    get new_user_session_path
    expect(response.body).not_to include(version)

    sign_in create(:user)
    get profile_path
    expect(response.parsed_body.at_css("header").text).to include(version)
    expect(response.parsed_body.at_css("main").text).to include("ChataHub #{version}")
  end
end
