require "rails_helper"

RSpec.describe UserPolicy do
  subject { described_class }

  let(:member) { build_stubbed(:user) }
  let(:owner) { build_stubbed(:user, :owner) }
  let(:admin) { build_stubbed(:user, :admin) }
  let(:other) { build_stubbed(:user) }

  permissions :show? do
    it "lets a user see only their own profile" do
      me = build_stubbed(:user)
      expect(subject).to permit(me, me)
      expect(subject).not_to permit(me, admin)
    end
  end

  permissions :update? do
    it "lets nobody edit someone else, not even an admin" do
      expect(subject).to permit(member, member)
      expect(subject).not_to permit(admin, member)
    end
  end

  permissions :index? do
    it "is for admins" do
      expect(subject).to permit(admin, User)
      expect(subject).not_to permit(owner, User)
      expect(subject).not_to permit(member, User)
    end
  end

  permissions :revoke_access?, :restore_access? do
    it "lets an admin, but never on themselves" do
      expect(subject).to permit(admin, other)
      expect(subject).not_to permit(admin, admin)
      expect(subject).not_to permit(owner, other)
      expect(subject).not_to permit(member, other)
    end
  end

  permissions :update_role? do
    it "lets an admin change someone else's role" do
      expect(subject).to permit(admin, other)
      expect(subject).to permit(admin, build_stubbed(:user, :admin))
    end

    it "denies an admin changing their own role" do
      expect(subject).not_to permit(admin, admin)
    end

    it "denies owners and members" do
      expect(subject).not_to permit(owner, other)
      expect(subject).not_to permit(member, other)
    end
  end
end
