# frozen_string_literal: true

class AddCarRegistryChoices < ActiveRecord::Migration[7.0]
  def up
    add_column :car_models, :retired, :boolean, null: false, default: false
    add_column :car_locations, :retired, :boolean, null: false, default: false

    create_table :car_colours do |t|
      t.string :name, null: false
      t.boolean :retired, null: false, default: false
      t.timestamps
    end
    add_index :car_colours, "LOWER(name)", unique: true, name: "idx_car_colours_lower_name"

    # The colours already in use, each in its most common spelling.
    execute <<~SQL
      INSERT INTO car_colours (name, created_at, updated_at)
      SELECT DISTINCT ON (LOWER(name)) name, NOW(), NOW()
      FROM (
        SELECT TRIM(colour) AS name, COUNT(*) AS cars
        FROM car_registry_entries
        WHERE TRIM(COALESCE(colour, '')) <> ''
        GROUP BY TRIM(colour)
      ) used
      ORDER BY LOWER(name), cars DESC, name
    SQL
  end

  def down
    drop_table :car_colours
    remove_column :car_locations, :retired
    remove_column :car_models, :retired
  end
end
