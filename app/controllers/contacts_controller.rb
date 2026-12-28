class ContactsController < ApplicationController
  def index
    authorize :contact
    @users = User.with_access.joined.not_admin.order(:name)
  end
end
