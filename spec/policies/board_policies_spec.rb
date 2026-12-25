require "rails_helper"

RSpec.describe "Board policies" do
  let(:author) { build_stubbed(:user) }
  let(:member) { build_stubbed(:user) }
  let(:owner) { build_stubbed(:user, :owner) }
  let(:admin) { build_stubbed(:user, :admin) }

  describe NotePolicy do
    subject { described_class }

    let(:note) { build_stubbed(:note, user: author) }

    permissions(:create?) { it { should permit(member, Note) } }

    permissions :pin? do
      it "is for owners and admins, not even the author" do
        [ owner, admin ].each { |user| expect(subject).to permit(user, note) }
        [ author, member ].each { |user| expect(subject).not_to permit(user, note) }
      end
    end

    permissions :destroy? do
      it "is for the author, owners and admins" do
        [ author, owner, admin ].each { |user| expect(subject).to permit(user, note) }
        expect(subject).not_to permit(member, note)
      end
    end
  end

  describe SupplyItemPolicy do
    subject { described_class }

    let(:item) { build_stubbed(:supply_item, user: author) }

    permissions(:create?, :update?) { it { should permit(member, item) } }

    permissions :destroy? do
      it "is for the author, owners and admins" do
        [ author, owner, admin ].each { |user| expect(subject).to permit(user, item) }
        expect(subject).not_to permit(member, item)
      end
    end
  end
end
