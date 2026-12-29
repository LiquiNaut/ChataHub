require "rails_helper"

RSpec.describe "About the cabin", type: :request do
  let(:params) { { guide_section: { title: "Voda", body: "Uzáver je v pivnici.\n<b>Pozor</b>" } } }

  it "needs a signed-in user" do
    get guide_sections_path

    expect(response).to redirect_to(new_user_session_path)
  end

  it "is only for reading for members" do
    section = create(:guide_section, title: "Kúrenie")
    sign_in create(:user)

    get guide_sections_path
    expect(response.body).to include("Kúrenie", section.body)
    expect(response.body).not_to include("Upraviť: Kúrenie", "Zmazať: Kúrenie", new_guide_section_path)

    [ -> { get new_guide_section_path }, -> { get edit_guide_section_path(section) } ].each do |request|
      request.call
      expect(response).to redirect_to(root_path)
    end
    expect { post guide_sections_path, params: }.not_to change(GuideSection, :count)
    patch(guide_section_path(section), params:)
    delete guide_section_path(section)
    expect(section.reload.title).to eq("Kúrenie")
  end

  it "says that owners have written nothing yet" do
    sign_in create(:user)
    get guide_sections_path

    expect(response.body).to include("Majitelia sem ešte nič nenapísali.")
  end

  it "lets an owner write, change and remove a section" do
    sign_in create(:user, :owner)
    get guide_sections_path
    expect(response.body).to include("Pred odchodom")
    get new_guide_section_path(title: "Voda")
    expect(response.parsed_body.at_css("#guide_section_title")["value"]).to eq("Voda")

    post(guide_sections_path, params:)
    follow_redirect!
    expect(response.body).to include("&lt;b&gt;Pozor&lt;/b&gt;")
    expect(response.parsed_body.css("a[href*='title=Voda']")).to be_empty

    section = GuideSection.sole
    patch guide_section_path(section), params: { guide_section: { title: "Voda a kúrenie", body: "Nové" } }
    expect(section.reload).to have_attributes(title: "Voda a kúrenie", body: "Nové")

    delete guide_section_path(section)
    expect(GuideSection.count).to eq(0)
  end

  it "explains missing and repeated values" do
    create(:guide_section, title: "Voda")
    sign_in create(:user, :owner)

    post guide_sections_path, params: { guide_section: { title: "voda", body: " " } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Názov už má iná časť", "Text musí byť vyplnený")
  end
end
