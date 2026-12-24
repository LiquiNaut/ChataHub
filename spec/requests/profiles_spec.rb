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
end
