class CreateOwners < ActiveRecord::Migration[8.1]
  def change
    create_table :owners do |t|
      t.string :login, null: false
      t.boolean :hidden, default: false, null: false

      t.timestamps
    end

    add_index :owners, "lower(login)", unique: true, name: "index_owners_on_lower_login"
  end
end
