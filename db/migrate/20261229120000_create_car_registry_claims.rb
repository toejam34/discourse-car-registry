# frozen_string_literal: true

class CreateCarRegistryClaims < ActiveRecord::Migration[7.0]
  def change
    create_table :car_registry_claims do |t|
      t.integer :entry_id, null: false
      t.integer :user_id, null: false
      t.integer :status, null: false, default: 0
      t.string :message, limit: 1000
      t.timestamps
    end

    add_index :car_registry_claims, %i[entry_id user_id], unique: true
    add_index :car_registry_claims, :user_id
  end
end
