require "rails_helper"

RSpec.describe "Contacts", type: :request do
  let(:rows) { response.parsed_body.css("[id^=contact_user_]").map { |row| row.text.squish } }

  it "needs a signed-in user" do
    get contacts_path

    expect(response).to redirect_to(new_user_session_path)
  end

  it "shows a member the phones of the others, never their emails" do
    member = create(:user, name: "Boris", phone: nil)
    jana = create(:user, :owner, name: "Jana", phone: "+421905111222")
    sign_in member

    get contacts_path

    expect(rows).to match([ "B Boris Ty Bez telefónu", "J Jana Majiteľ +421 905 111 222" ])
    expect(response.parsed_body.at_css("a[href='tel:+421905111222']")["aria-label"]).to include("Jana")
    expect(response.body).not_to include(jana.email)
  end

  it "leaves out admins, people without access and pending invitations" do
    member = create(:user, name: "Boris")
    create(:user, :admin, name: "Admin")
    create(:user, name: "Bývalý").revoke_access!
    User.invite!({ email: "anka@example.com", name: "Anka" }, member)
    joined = User.invite!({ email: "eva@example.com", name: "Eva" }, member)
    joined.accept_invitation!
    sign_in member

    get contacts_path

    expect(rows).to match([ start_with("B Boris"), start_with("E Eva") ])
  end
end
