# frozen_string_literal: true

module ::CarRegistry
  # Admins only: checks an export of the old register against the entries here,
  # and applies it once when asked to.
  class OldRegisterController < ::ApplicationController
    requires_plugin ::CarRegistry::PLUGIN_NAME

    MAX_SIZE = 10.megabytes

    before_action :ensure_admin

    def create
      if ::CarRegistry::OldRegister.applied?
        return render_json_error(I18n.t("car_registry.errors.old_register_applied"))
      end

      file = params.require(:file)
      if !file.respond_to?(:read) || file.size > MAX_SIZE
        return render_json_error(I18n.t("car_registry.errors.old_register_invalid"))
      end

      register = ::CarRegistry::OldRegister.new(file.read)
      report = register.report
      register.apply! if params[:apply] == "true"

      render json: { report: report, applied: params[:apply] == "true" }
    rescue ::CarRegistry::OldRegister::InvalidFile
      render_json_error(I18n.t("car_registry.errors.old_register_invalid"))
    end
  end
end
