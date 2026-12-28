class ContactsController < ApplicationController
  def index
    authorize :contact
    @users = User.with_access.joined.order(:name)
  end
end
