# frozen_string_literal: true

module ::CarRegistry
  class CarRegistryEntry < ::ActiveRecord::Base
    self.table_name = "car_registry_entries"

    belongs_to :user, class_name: "::User", optional: true
    belongs_to :car_model,
               class_name: "::CarRegistry::CarModel",
               foreign_key: :model_id,
               optional: true
    belongs_to :car_location,
               class_name: "::CarRegistry::CarLocation",
               foreign_key: :location_id,
               optional: true

    has_many :claims,
             class_name: "::CarRegistryClaim",
             foreign_key: :entry_id,
             dependent: :delete_all

    validates :username, presence: true

    before_save :sync_username_from_user
    before_save :tidy_colour, if: :colour_changed?
    # Declared to run before the claims themselves are deleted.
    before_destroy :remove_claims_from_review, prepend: true

    def sync_username_from_user
      self.username = user.username if user.present?
    end

    private

    # Reuses the spelling already in the registry, so "mars red" is saved as
    # "Mars Red" and the list of colours stays short.
    def tidy_colour
      self.colour = colour.to_s.squish
      return if colour.blank?

      existing =
        self
          .class
          .where("LOWER(colour) = ?", colour.downcase)
          .where.not(id: id)
          .group(:colour)
          .order(Arel.sql("COUNT(*) DESC, colour"))
          .pick(:colour)
      self.colour = existing if existing
    end

    def remove_claims_from_review
      ::ReviewableCarClaim.where(
        target_type: "CarRegistryClaim",
        target_id: claims.select(:id),
      ).destroy_all
    end
  end
end

CarRegistryEntry = ::CarRegistry::CarRegistryEntry unless defined?(CarRegistryEntry)
