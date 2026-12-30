# frozen_string_literal: true

module ::CarRegistry
  class CarLocation < ::ActiveRecord::Base
    include AlphabeticalChoice

    self.table_name = "car_locations"

    has_many :car_registry_entries,
             class_name: "::CarRegistry::CarRegistryEntry",
             foreign_key: :location_id

    before_validation { self.name = name.to_s.squish }
    validates :name, presence: true, uniqueness: { case_sensitive: false }, length: { maximum: 100 }

    # Deleting one that's in use would leave its cars blank. It can be retired.
    before_destroy :keep_if_used

    default_scope { order(:position, :name) }

    # How many entries use each one, by id.
    def self.entry_counts
      ::CarRegistry::CarRegistryEntry.group(:location_id).count
    end

    private

    def keep_if_used
      return unless car_registry_entries.exists?

      errors.add(:base, I18n.t("car_registry.errors.choice_in_use"))
      throw :abort
    end
  end
end

CarLocation = ::CarRegistry::CarLocation unless defined?(CarLocation)
