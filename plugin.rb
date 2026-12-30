# frozen_string_literal: true

# name: discourse-car-registry
# about: A native vehicle and car registry directory for TurboRenault
# version: 0.7.0
# authors: Andy
# url: https://github.com/toejam34/discourse-car-registry

enabled_site_setting :car_registry_enabled

add_admin_route "car_registry.title", "discourse-car-registry", use_new_show_route: true

register_asset "stylesheets/car-registry.scss"

%w[
  arrow-down
  arrow-up
  box-archive
  clock-rotate-left
  lock
  magnifying-glass
  car
  check
  pencil
  plus
  sort
  trash-can
  xmark
].each { |icon| register_svg_icon icon }

module ::CarRegistry
  PLUGIN_NAME = "discourse-car-registry"

  def self.can_add_cars?(user)
    user.present? && (SiteSetting.car_registry_allow_all_users_to_add || user.admin?)
  end
end

Discourse::Application.routes.append do
  get "/cars" => "car_registry/cars#index"
  get "/cars/meta" => "car_registry/cars#meta"
  post "/cars" => "car_registry/cars#create"
  post "/cars/old-register" => "car_registry/old_register#create"
  put "/cars/:id" => "car_registry/cars#update"
  delete "/cars/:id" => "car_registry/cars#destroy"
  post "/cars/:id/claim" => "car_registry/claims#create"

  # So the admin page can be opened directly or refreshed.
  get "/admin/plugins/discourse-car-registry/lists" => "admin/plugins#index",
      :constraints => AdminConstraint.new

  scope "/admin/car-registry/choices", constraints: AdminConstraint.new do
    get "/" => "car_registry/admin/choices#index"
    post "/:kind" => "car_registry/admin/choices#create"
    put "/:kind/order" => "car_registry/admin/choices#reorder"
    put "/:kind/:id" => "car_registry/admin/choices#update"
    delete "/:kind/:id" => "car_registry/admin/choices#destroy"
  end
end

after_initialize do
  require_relative "lib/car_registry/old_register"
  require_relative "app/models/car_model"
  require_relative "app/models/car_location"
  require_relative "app/models/car_colour"
  require_relative "app/models/car_registry_entry"
  require_relative "app/models/car_registry_claim"
  require_relative "app/models/reviewable_car_claim"
  require_relative "app/serializers/car_model_serializer"
  require_relative "app/serializers/car_location_serializer"
  require_relative "app/serializers/car_registry_entry_serializer"
  require_relative "app/serializers/reviewable_car_claim_serializer"
  require_relative "app/controllers/car_registry/cars_controller"
  require_relative "app/controllers/car_registry/claims_controller"
  require_relative "app/controllers/car_registry/old_register_controller"
  require_relative "app/controllers/car_registry/admin/choices_controller"

  register_reviewable_type ReviewableCarClaim

  # A member's own cars, shown on their profile.
  add_to_serializer(
    :user,
    :registered_cars,
    include_condition: -> { SiteSetting.car_registry_enabled },
  ) do
    CarRegistry::CarRegistryEntry
      .where(user_id: object.id)
      .where(CarRegistry::CarRegistryEntry.details_visible_sql(scope&.user))
      .includes(:car_model)
      .order(Arel.sql("owner_position > 1 OR sold_on IS NOT NULL"), :id)
      .limit(20)
      .map do |car|
        {
          id: car.id,
          username: car.username,
          model_name: car.car_model&.name,
          colour: car.colour,
          plaque_number: car.plaque_number,
          plaque_type: car.plaque_type,
          forum_name: car.forum_name,
          previous: car.owner_position > 1 || car.sold_on.present?,
        }
      end
  end
end
