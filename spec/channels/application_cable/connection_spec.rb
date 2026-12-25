require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  def connect_as(user)
    connect "/cable", env: { "warden" => instance_double(Warden::Proxy, user:) }
  end

  it "accepts a signed-in user only" do
    user = build_stubbed(:user)
    connect_as(user)
    expect(connection.current_user).to eq(user)

    expect { connect_as(nil) }.to have_rejected_connection
  end
end
