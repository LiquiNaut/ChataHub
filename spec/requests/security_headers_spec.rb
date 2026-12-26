require "rails_helper"

RSpec.describe "Content security policy", type: :request do
  def policy = response.headers["Content-Security-Policy"]

  it "runs only our scripts" do
    get new_user_session_path

    expect(policy).to include("default-src 'self'", "object-src 'none'", "frame-ancestors 'none'")
    expect(policy).to include("form-action 'self' https://checkout.stripe.com")
    expect(policy).not_to include("unsafe")

    nonce = policy[/script-src 'self' 'nonce-([^']+)'/, 1]
    expect(nonce).to be_present
    inline = response.parsed_body.css("script:not([src])")
    expect(inline).not_to be_empty
    expect(inline.map { |script| script["nonce"] }).to all(eq(nonce))
  end

  it "uses a new nonce every time" do
    policies = 2.times.map { get(new_user_session_path) && policy }

    expect(policies.uniq.size).to eq(2)
  end

  it "has no inline styles, they would be blocked" do
    create(:cabin)
    sign_in create(:user, :admin)

    [ root_path, board_path, reservations_path, photos_path, profile_path, errors_path ].each do |path|
      get path
      expect(response.parsed_body.css("[style], [onclick]")).to be_empty, path
    end
  end
end
