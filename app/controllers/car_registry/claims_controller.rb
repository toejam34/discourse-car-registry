# frozen_string_literal: true

module ::CarRegistry
  class ClaimsController < ::ApplicationController
    requires_plugin ::CarRegistry::PLUGIN_NAME

    before_action :ensure_logged_in

    def create
      raise Discourse::NotFound unless SiteSetting.car_registry_enabled
      raise Discourse::InvalidAccess unless ::CarRegistry.can_add_cars?(current_user)

      entry = ::CarRegistry::CarRegistryEntry.find(params[:id])
      return render_json_error(I18n.t("car_registry.errors.has_owner")) if entry.user
      if entry.claims.exists?(user_id: current_user.id)
        return render_json_error(I18n.t("car_registry.errors.already_claimed"))
      end

      RateLimiter.new(current_user, "car-registry-claim", 10, 1.day).performed!

      ::CarRegistryClaim.submit!(entry: entry, user: current_user, message: params[:message])
      render json: success_json
    rescue ActiveRecord::RecordInvalid => error
      render_json_error(error.record)
    end
  end
end
