require "rails_helper"

RSpec.describe "Content security policy" do
  let(:user) { create(:user, :admin) }

  # The browser logs everything it refuses
  def refused = page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)

  it "blocks nothing of ours, but a foreign script" do
    create(:cabin)
    create(:photo)
    sign_in user

    [ root_path, board_path, reservations_path, photos_path, photo_path(Photo.last), profile_path, errors_path, new_user_invitation_path ].each do |path|
      visit path
      expect(page).to have_css("h1, h2")
    end
    # Turbo keeps the first page's policy
    visit root_path
    click_link "Nástenka"
    expect(page).to have_css("h1", text: "Nástenka")
    expect(refused).to be_empty

    page.execute_script("const s = document.createElement('div'); s.innerHTML = '<img src=x onerror=\"window.hacked = true\">'; document.body.append(s)")
    page.document.synchronize { raise Capybara::ElementNotFound if refused.empty? }
    expect(page.evaluate_script("window.hacked")).to be_nil
  end
end
