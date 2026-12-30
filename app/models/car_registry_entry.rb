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

    PLAQUE_TYPES = %w[uk non_uk].freeze
    # Everything about the owner, as opposed to the car. Never shown to others
    # when the owner's details are hidden.
    PRIVATE_FIELDS = %i[
      user_id
      username
      reg_number
      car_reg_date
      forum_name
      unique_information
      owned_from
      sold_on
    ].freeze

    # Rows whose private fields the given user may see.
    def self.details_visible_sql(user)
      return "TRUE" if user&.admin?

      own = user ? " OR car_registry_entries.user_id = #{user.id.to_i}" : ""
      "(NOT car_registry_entries.details_hidden#{own})"
    end

    scope :latest_owners, -> { where(owner_position: 1) }

    validates :username, presence: true
    validates :plaque_type, inclusion: { in: PLAQUE_TYPES }, allow_nil: true
    validate :sold_after_bought

    before_validation { self.plaque_type = plaque_type.presence }
    before_save :sync_username_from_user
    before_save :tidy_colour, if: :colour_changed?
    # Declared to run before the claims themselves are deleted.
    before_destroy :remove_claims_from_review, prepend: true
    after_destroy :close_gap_in_owners

    def sync_username_from_user
      self.username = user.username if user.present?
    end

    # Without a member the entry keeps the name it's listed under.
    def assign_owner(member)
      self.user = member
      self.username = member.username if member
    end

    def details_visible_to?(viewer)
      !details_hidden || viewer&.admin? || (user_id.present? && user_id == viewer&.id)
    end

    def owned_by?(viewer)
      viewer.present? && user_id == viewer.id
    end

    # Cars already listed with this model and plaque, by their latest owner. A
    # plaque type only rules a car out when both types are known.
    def possible_same_cars
      number = plaque_number.to_s[/\d+/].to_i
      return self.class.none if model_id.blank? || number.zero?

      scope =
        self
          .class
          .latest_owners
          .where(model_id: model_id)
          .where.not(id: id)
          .where("SUBSTRING(plaque_number FROM '[0-9]+')::numeric = ?", number)
      scope = scope.where(plaque_type: [plaque_type, nil]) if plaque_type
      scope
    end

    # Saves this new entry as the latest owner of the car that `previous` is
    # listed under. Everyone already listed moves down one.
    def save_as_new_owner_of(previous)
      self.class.transaction do
        previous.lock!
        self.car_id = previous.car_id || previous.id
        self.owner_position = 1
        # What the new owner left blank about the car itself is already known.
        %i[plaque_type colour trim].each { |f| self[f] = previous[f] if self[f].blank? }

        previous.update_columns(car_id: car_id) if previous.car_id.nil?
        self.class.where(car_id: car_id).update_all("owner_position = owner_position + 1")
        save || raise(ActiveRecord::Rollback)
      end
      persisted?
    end

    private

    def sold_after_bought
      return if owned_from.blank? || sold_on.blank? || sold_on >= owned_from

      errors.add(:base, I18n.t("car_registry.errors.sold_before_bought"))
    end

    # The owner before becomes the latest one again.
    def close_gap_in_owners
      return if car_id.nil?

      self
        .class
        .where(car_id: car_id)
        .where("owner_position > ?", owner_position)
        .update_all("owner_position = owner_position - 1")
    end

    # Reuses the spelling already in the registry, so "mars red" is saved as
    # "Mars Red" and the list of colours stays short.
    def tidy_colour
      self.colour = colour.to_s.squish
      return if colour.blank?

      existing = ::CarRegistry::CarColour.named(colour)
      existing ? self.colour = existing.name : ::CarRegistry::CarColour.remember(colour)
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
