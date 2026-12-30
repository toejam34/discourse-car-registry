# frozen_string_literal: true

module ::CarRegistry
  # A colour offered while typing one in. Entries hold the colour as text, so
  # members can still type one that isn't here, and it's then added.
  class CarColour < ::ActiveRecord::Base
    self.table_name = "car_colours"

    before_validation { self.name = name.to_s.squish }
    validates :name, presence: true, uniqueness: { case_sensitive: false }, length: { maximum: 100 }

    after_update :rename_on_entries, if: :saved_change_to_name?
    before_destroy :keep_if_used

    default_scope { order(Arel.sql("LOWER(car_colours.name)")) }

    def self.named(name)
      unscoped.find_by("LOWER(name) = ?", name.to_s.squish.downcase)
    end

    def self.remember(name)
      now = Time.zone.now
      insert({ name: name, created_at: now, updated_at: now }) if named(name).nil?
    end

    # How many entries use each colour, by its name in lower case.
    def self.entry_counts
      ::CarRegistry::CarRegistryEntry.group("LOWER(TRIM(colour))").count
    end

    private

    def entries_named(value)
      ::CarRegistry::CarRegistryEntry.where("LOWER(TRIM(colour)) = ?", value.to_s.downcase)
    end

    def rename_on_entries
      entries_named(name_before_last_save).update_all(colour: name)
    end

    def keep_if_used
      return unless entries_named(name).exists?

      errors.add(:base, I18n.t("car_registry.errors.choice_in_use"))
      throw :abort
    end
  end
end
