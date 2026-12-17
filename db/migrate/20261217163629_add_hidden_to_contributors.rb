class AddHiddenToContributors < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_column :contributors, :hidden, :boolean, default: false, null: false
    add_index :contributors, :email, where: "hidden", name: "index_contributors_on_hidden_email", algorithm: :concurrently
  end
end
