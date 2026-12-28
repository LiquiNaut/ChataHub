class CallContactsController < ApplicationController
  before_action -> { authorize CallContact }

  def index
    @call_contact = CallContact.new
  end

  def create
    @call_contact = CallContact.new(params.expect(call_contact: %i[name phone]).merge(cabin: current_cabin))

    if @call_contact.save
      redirect_to call_contacts_path, notice: "#{@call_contact.name} je v zozname."
    else
      render :index, status: :unprocessable_content
    end
  end

  def destroy
    CallContact.find(params[:id]).destroy!
    redirect_to call_contacts_path, notice: "Kontakt je odstránený."
  end
end
