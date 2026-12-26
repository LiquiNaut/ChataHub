class AddAccessRevokedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :access_revoked_at, :datetime
  end
end
