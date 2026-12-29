# Read-only, the list is changed in the console
class CallContactsController < ApplicationController
  def index
    authorize CallContact
    @call_contacts = current_cabin.call_contacts.order(:id)
  end
end
