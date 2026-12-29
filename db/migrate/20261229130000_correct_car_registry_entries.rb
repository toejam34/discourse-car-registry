# frozen_string_literal: true

# One-off clean-up of the imported registry. The original of every changed value
# is kept in car_registry_corrections. updated_at is left alone so the "recently
# updated" order doesn't change.
class CorrectCarRegistryEntries < ActiveRecord::Migration[7.0]
  # column => { new value => old values }. Matching ignores spaces at the ends.
  CORRECTIONS = {
    "colour" => {
      "Iliad Blue" => ["Illiad Blue", "Illiade Blue", "Iliad blue", "Illiad blue"],
      "Mars Red" => ["Mars red"],
      "Ultra Red" => ["Ultra red"],
      "Blue" => ["Blue!"],
      "White" => ["blanco"],
      "" => %w[0 1],
    },
    "trim" => {
      "Privilege" => %w[Privilge, Privelige Privilge Privelege],
      "GT Turbo" => ["Gt Turbo"],
      "Cup" => ["CUP"],
      "" => %w[. -],
    },
    "username" => {
      "Unknown" => %w[unknown UNKNOWN],
    },
    "plaque_number" => {
      "" => ["0"],
    },
    "reg_number" => {
      "" => %w[000 00000 -],
    },
  }

  def up
    create_table :car_registry_corrections do |t|
      t.integer :entry_id, null: false
      t.string :field, null: false
      t.text :old_value
      t.text :new_value
    end

    CORRECTIONS.each do |field, corrections|
      corrections.each do |new_value, old_values|
        list = old_values.map { |value| connection.quote(value) }.join(", ")
        correct(field, connection.quote(new_value), "TRIM(#{field}) IN (#{list})")
      end
    end

    # &amp; goes last so that nothing is decoded twice.
    %w[username unique_information].each do |field|
      decoded =
        "REPLACE(REPLACE(REPLACE(REPLACE(#{field}, '&quot;', '\"'), '&lt;', '<'), '&gt;', '>'), '&amp;', '&')"
      correct(field, decoded, "#{field} <> #{decoded}")
    end
  end

  def down
    execute <<~SQL
      UPDATE car_registry_entries
      SET #{%w[colour trim username plaque_number reg_number unique_information].map { |f| "#{f} = COALESCE((SELECT old_value FROM car_registry_corrections c WHERE c.entry_id = car_registry_entries.id AND c.field = '#{f}' ORDER BY c.id LIMIT 1), #{f})" }.join(", ")}
    SQL
    drop_table :car_registry_corrections
  end

  private

  def correct(field, new_value, condition)
    execute <<~SQL
      INSERT INTO car_registry_corrections (entry_id, field, old_value, new_value)
      SELECT id, '#{field}', #{field}, #{new_value}
      FROM car_registry_entries
      WHERE #{condition}
    SQL
    execute "UPDATE car_registry_entries SET #{field} = #{new_value} WHERE #{condition}"
  end
end
