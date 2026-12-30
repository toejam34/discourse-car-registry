# frozen_string_literal: true

module ::CarRegistry
  class CarRegistryEntrySerializer < ::ApplicationSerializer
    attributes :id,
               :user_id,
               :username,
               :avatar_url,
               :model_id,
               :model_name,
               :location_id,
               :location_name,
               :colour,
               :trim,
               :plaque_number,
               :reg_number,
               :car_reg_date,
               :car_reg_date_formatted,
               :forum_name,
               :unique_information,
               :created_at,
               :updated_at,
               :can_edit,
               :can_claim,
               :claim_status,
               :plaque_type,
               :owned_from,
               :sold_on,
               :details_hidden,
               :details_visible,
               :previous_owners

    ::CarRegistry::CarRegistryEntry::PRIVATE_FIELDS.each do |field|
      define_method(field) { object.public_send(field) if details_visible }
    end

    def details_visible
      object.details_visible_to?(scope&.user)
    end

    # Only sent for a car's latest owner, when the list has looked them up.
    def previous_owners
      (@options[:previous_owners][object.id] || []).map do |entry|
        self.class.new(entry, scope: scope, root: false, claims: @options[:claims]).as_json
      end
    end

    def include_previous_owners?
      @options[:previous_owners].present?
    end

    def avatar_url
      return if !details_visible

      template = object.user&.avatar_template
      return nil if template.blank?

      template.sub("{size}", "45")
    end

    def model_name
      object.car_model&.name
    end

    def location_name
      object.car_location&.name
    end

    def car_reg_date_formatted
      car_reg_date&.strftime("%d/%m/%Y")
    end

    def can_claim
      object.user.blank? && claim_status.nil? && ::CarRegistry.can_add_cars?(scope&.user)
    end

    # The viewer's own claim on this car, if there is one.
    def claim_status
      return if scope&.user.blank? || object.user.present?

      claims = @options[:claims]
      claims ? claims[object.id] : object.claims.find_by(user_id: scope.user.id)&.status
    end

    def can_edit
      return false unless scope&.user

      scope.user.admin? || (object.user_id.present? && object.user_id == scope.user.id)
    end
  end
end

CarRegistryEntrySerializer = ::CarRegistry::CarRegistryEntrySerializer unless defined?(
  CarRegistryEntrySerializer
)
