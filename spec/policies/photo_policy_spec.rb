require "rails_helper"

RSpec.describe PhotoPolicy do
  subject { described_class }

  let(:author) { build_stubbed(:user) }
  let(:photo) { Photo.new(user_id: author.id) }

  permissions :index?, :show?, :create? do
    it { should permit(build_stubbed(:user), photo) }
  end

  permissions :destroy? do
    it "is for the author, owners and admins" do
      [ author, build_stubbed(:user, :owner), build_stubbed(:user, :admin) ].each { |user| expect(subject).to permit(user, photo) }
      expect(subject).not_to permit(build_stubbed(:user), photo)
    end
  end
end
