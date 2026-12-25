require "rails_helper"

RSpec.describe "Error tracking", type: :request do
  let(:admin) { create(:user, :admin) }

  def report(error, **)
    Rails.error.report(error, handled: false, **)
  end

  let(:recorded) { SolidErrors::Error.sole }

  it "has an up-to-date schema" do
    expect(SolidErrors).to be_migrated
  end

  describe "dashboard" do
    before { report(StandardError.new("Pokazený kotol")) }

    it "shows errors to an admin" do
      sign_in admin

      get "/errors"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Pokazený kotol", "Nevyriešené")
    end

    it "shows where an error happened" do
      sign_in admin

      get error_path(recorded)

      expect(response.body).to include("Pokazený kotol", "StandardError", "Kde", "spec/requests/errors_spec.rb")
    end

    it "names the error and says what to do" do
      report(Payments::Unavailable.new("Timed out"))
      sign_in admin

      get errors_path
      expect(response.body).to include("Stripe neodpovedá", "Timed out", "Payments::Unavailable", "Neočakávaná chyba")

      get error_path(SolidErrors::Error.find_by!(exception_class: "Payments::Unavailable"))
      expect(response.parsed_body.at_css("h1").text).to eq("Stripe neodpovedá")
      expect(response.body).to include("Výpadok býva krátky", "Timed out", "Payments::Unavailable")
    end

    it "moves a resolved error to the other tab" do
      sign_in admin

      patch resolve_error_path(recorded)

      expect(response).to redirect_to(errors_path)
      follow_redirect!
      expect(response.body).to include("Chyba je označená ako vyriešená.", "Všetko funguje")
      get errors_path(scope: "resolved")
      expect(response.body).to include("Pokazený kotol")
      get error_path(recorded)
      expect(response.body).not_to include("Označiť ako vyriešenú")
    end

    it "resolves only the selected errors" do
      report(StandardError.new("Prasknutá rúra"))
      report(StandardError.new("Nechaj ma"))
      picked = SolidErrors::Error.where(message: [ "Pokazený kotol", "Prasknutá rúra" ])
      sign_in admin

      patch resolve_selected_errors_path, params: { ids: picked.ids }

      follow_redirect!
      expect(response.body).to include("Označené ako vyriešené: 2.", "Nechaj ma")
      expect(SolidErrors::Error.unresolved.pluck(:message)).to eq([ "Nechaj ma" ])
    end

    it "changes nothing without a valid selection" do
      sign_in admin

      [ {}, { ids: [ "abc" ] }, { ids: { a: 1 } } ].each do |params|
        patch resolve_selected_errors_path, params: params
        expect(flash[:alert]).to eq("Nie je vybraná žiadna chyba.")
      end
      expect(recorded).not_to be_resolved
    end

    it "is forbidden for members and owners" do
      [ create(:user), create(:user, :owner) ].each do |user|
        sign_in user
        get "/errors"
        expect(response).to redirect_to(root_path)
        patch resolve_error_path(recorded)
        expect(response).to redirect_to(root_path)
        patch resolve_selected_errors_path, params: { ids: [ recorded.id ] }
        expect(response).to redirect_to(root_path)
        expect(recorded).not_to be_resolved
      end
    end

    it "sends a guest to the login page" do
      get "/errors"

      expect(response).to redirect_to("/users/sign_in")
    end

    it "is linked from the profile only for an admin" do
      sign_in admin
      get profile_path
      expect(response.body).to include('href="/errors"')

      sign_in create(:user, :owner)
      get profile_path
      expect(response.body).not_to include('href="/errors"')
    end
  end

  describe "recording" do
    it "records a crashed request without its params" do
      sign_in admin
      create(:cabin)
      allow(CalendarMonth).to receive(:new).and_raise("Kalendár spadol")

      expect { get calendar_path(month: "2027-01", secret: "tajomstvo") }.to raise_error("Kalendár spadol")

      expect(recorded.message).to eq("Kalendár spadol")
      expect(recorded.occurrences.sole.context.to_s).to include("CalendarsController#show")
      expect(recorded.occurrences.sole.context.to_s).not_to include("tajomstvo")
    end

    it "records a failed email job without its token" do
      allow_any_instance_of(Mail::Message).to receive(:deliver).and_raise(Net::OpenTimeout)
      allow(Devise.token_generator).to receive(:generate).and_return(%w[surovy-token digest])

      expect {
        perform_enqueued_jobs { admin.send_reset_password_instructions }
      }.to raise_error(/Net::OpenTimeout/)

      expect(recorded.occurrences.sole.context.to_s).to include("MailDeliveryJob")
      expect(SolidErrors::Occurrence.sole.attributes.to_s).not_to include("surovy-token")
    end

    it "keeps row data out of database errors" do
      error = begin
        User.transaction(requires_new: true) { admin.update_column(:name, nil) }
      rescue ActiveRecord::NotNullViolation => e
        e
      end
      expect(error.message).to include(admin.email)

      report(error)

      expect(recorded.message).to include("null value in column")
      expect([ recorded, recorded.occurrences.sole ].map(&:attributes).to_s).not_to include(admin.email)
    end
  end

  describe "email" do
    around do |example|
      SolidErrors.email_to = "spravca@example.com"
      example.run
    ensure
      SolidErrors.email_to = nil
    end

    def report_boiler
      report(StandardError.new("Pokazený kotol"))
    end

    it "arrives once for a repeated error and again when it comes back" do
      expect { perform_enqueued_jobs { 3.times { report_boiler } } }
        .to change { ActionMailer::Base.deliveries.size }.by(1)
      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq([ "spravca@example.com" ])
      expect(mail.subject).to eq("ChataHub – chyba: Neočakávaná chyba")
      expect(mail.html_part.body.to_s).to include("Pokazený kotol", "Tento typ ešte nemá vlastný popis", error_path(recorded))
      expect(SolidErrors::Error.sole.occurrences.count).to eq(3)

      SolidErrors::Error.sole.update!(resolved_at: Time.current)

      expect { perform_enqueued_jobs { report_boiler } }
        .to change { ActionMailer::Base.deliveries.size }.by(1)
    end

    it "does not loop when the error email fails" do
      allow_any_instance_of(Mail::Message).to receive(:deliver).and_raise(Net::OpenTimeout)

      perform_enqueued_jobs { report_boiler }

      expect(SolidErrors::Error.pluck(:exception_class)).to contain_exactly("StandardError", "Net::OpenTimeout")
      expect(enqueued_jobs).to be_empty
    end
  end
end
