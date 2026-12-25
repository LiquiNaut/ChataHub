require "rails_helper"

RSpec.describe "Installing the app", type: :request do
  it "has a manifest with existing icons, without signing in" do
    get pwa_manifest_path(format: :json)

    expect(response).to have_http_status(:ok)
    manifest = response.parsed_body
    expect(manifest).to include("name" => "ChataHub", "start_url" => "/", "display" => "standalone")
    manifest["icons"].each do |icon|
      # Width and height from the PNG header
      size = Rails.public_path.join(icon["src"].delete_prefix("/")).binread(8, 16).unpack("N2")
      expect(size.join("x")).to eq(icon["sizes"])
    end
  end

  it "serves the worker without signing in, never cached for long" do
    get pwa_service_worker_path(format: :js)

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/javascript")
    expect(response.headers["Cache-Control"]).to include("max-age=0")
  end

  it "links the manifest and explains the steps in the profile" do
    sign_in create(:user)
    get profile_path

    expect(response.parsed_body.at_css("link[rel=manifest]")[:href]).to eq("/manifest.json")
    expect(response.body).to include("Pridať na plochu", "Inštalovať")
  end
end
