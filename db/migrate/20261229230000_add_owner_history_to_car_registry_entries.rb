# frozen_string_literal: true

class AddOwnerHistoryToCarRegistryEntries < ActiveRecord::Migration[7.0]
  def change
    change_table :car_registry_entries, bulk: true do |t|
      # UK and non-UK cars had separate plaque numbers: "uk", "non_uk" or unknown.
      t.string :plaque_type
      # Entries for the same car share a car_id. An entry on its own has none.
      t.integer :car_id
      # 1 is the car's latest owner, 2 the one before, and so on.
      t.integer :owner_position, null: false, default: 1
      t.date :owned_from
      t.date :sold_on
      t.boolean :details_hidden, null: false, default: false
    end

    add_index :car_registry_entries, %i[car_id owner_position]
  end
end
