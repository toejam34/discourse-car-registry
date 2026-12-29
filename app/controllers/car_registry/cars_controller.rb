# frozen_string_literal: true

module ::CarRegistry
  class CarsController < ::ApplicationController
    requires_plugin ::CarRegistry::PLUGIN_NAME

    # Each sort is a list of SQL expressions. A NULL always sorts last, so values
    # that mean "not known" (blank, plaque 0, member "unknown") are made NULL.
    # The keys match SORT_KEYS in the cars Ember controller.
    SORTS = {
      "user" => ["NULLIF(NULLIF(LOWER(TRIM(car_registry_entries.username)), ''), 'unknown')"],
      "model" => ["LOWER(car_models.name)"],
      "colour" => ["NULLIF(LOWER(TRIM(car_registry_entries.colour)), '')"],
      "trim" => ["NULLIF(LOWER(TRIM(car_registry_entries.trim)), '')"],
      "location" => ["LOWER(car_locations.name)"],
      # Plaques are stored as text, so sort on the number inside: 9 before 10.
      "plaque" => [
        "NULLIF(SUBSTRING(car_registry_entries.plaque_number FROM '[0-9]+')::numeric, 0)",
        "NULLIF(LOWER(TRIM(car_registry_entries.plaque_number)), '')",
      ],
      "reg_number" => ["NULLIF(LOWER(TRIM(car_registry_entries.reg_number)), '')"],
      "reg_date" => ["car_registry_entries.car_reg_date"],
      "forum_name" => ["NULLIF(LOWER(TRIM(car_registry_entries.forum_name)), '')"],
    }.freeze

    skip_before_action :check_xhr, only: %i[index meta]
    before_action :ensure_car_registry_enabled
    before_action :ensure_logged_in, only: %i[create update destroy]
    before_action :ensure_user_can_add, only: :create

    def index
      respond_to do |format|
        format.html { render "default/empty" }
        format.json do
          entries = ::CarRegistry::CarRegistryEntry.includes(:user, :car_model, :car_location)
          entries = apply_filters(entries)

          total_count = entries.count
          per_page = (params[:per_page].presence || 50).to_i.clamp(10, 100)
          total_pages = [(total_count.to_f / per_page).ceil, 1].max
          page = [params[:page].to_i, 1].max
          page = total_pages if page > total_pages

          entries = apply_sort(entries).offset((page - 1) * per_page).limit(per_page)

          render json: {
                   cars:
                     serialize_data(
                       entries,
                       ::CarRegistry::CarRegistryEntrySerializer,
                       claims: own_claims(entries),
                     ),
                   meta: {
                     total: total_count,
                     total_pages: total_pages,
                     page: page,
                     per_page: per_page,
                   },
                 }
        end
      end
    end

    def meta
      render json: {
               models:
                 serialize_data(::CarRegistry::CarModel.all, ::CarRegistry::CarModelSerializer),
               locations:
                 serialize_data(
                   ::CarRegistry::CarLocation.all,
                   ::CarRegistry::CarLocationSerializer,
                 ),
               colours:
                 ::CarRegistry::CarRegistryEntry
                   .where.not(colour: [nil, ""])
                   .distinct
                   .order(:colour)
                   .pluck(:colour),
             }
    end

    def create
      entry = ::CarRegistry::CarRegistryEntry.new(car_params)
      entry.user = current_user
      entry.username = current_user.username

      if entry.save
        render_serialized(entry, ::CarRegistry::CarRegistryEntrySerializer)
      else
        render_json_error(entry)
      end
    end

    def update
      entry = ::CarRegistry::CarRegistryEntry.find(params[:id])
      raise Discourse::InvalidAccess unless can_edit?(entry)

      if entry.update(car_params)
        render_serialized(entry, ::CarRegistry::CarRegistryEntrySerializer)
      else
        render_json_error(entry)
      end
    end

    def destroy
      entry = ::CarRegistry::CarRegistryEntry.find(params[:id])
      raise Discourse::InvalidAccess unless can_edit?(entry)

      entry.destroy!
      render json: success_json
    end

    private

    def ensure_car_registry_enabled
      raise Discourse::NotFound unless SiteSetting.car_registry_enabled
    end

    def ensure_user_can_add
      raise Discourse::InvalidAccess unless ::CarRegistry.can_add_cars?(current_user)
    end

    def own_claims(entries)
      return {} if current_user.blank?

      ::CarRegistryClaim
        .where(user_id: current_user.id, entry_id: entries.map(&:id))
        .to_h { |claim| [claim.entry_id, claim.status] }
    end

    def can_edit?(entry)
      current_user.admin? || entry.user_id == current_user.id
    end

    def apply_filters(relation)
      if params[:model_id].present? && params[:model_id] != "0"
        relation = relation.where(model_id: params[:model_id].to_i)
      end

      if params[:location_id].present? && params[:location_id] != "0"
        relation = relation.where(location_id: params[:location_id].to_i)
      end

      if params[:colour].present?
        colour = "%#{::ActiveRecord::Base.sanitize_sql_like(params[:colour].to_s.downcase)}%"
        relation = relation.where("LOWER(colour) LIKE ?", colour)
      end

      if params[:q].present?
        query = "%#{::ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.downcase)}%"
        relation =
          relation.where(
            "LOWER(username) LIKE :q OR LOWER(reg_number) LIKE :q OR LOWER(plaque_number) LIKE :q OR LOWER(forum_name) LIKE :q OR LOWER(unique_information) LIKE :q",
            q: query,
          )
      end

      relation
    end

    def apply_sort(relation)
      expressions = SORTS[params[:sort].to_s]
      return relation.order(updated_at: :desc, id: :desc) if expressions.blank?

      direction = params[:dir].to_s == "desc" ? "DESC" : "ASC"
      order = expressions.map { |sql| "#{sql} #{direction} NULLS LAST" }.join(", ")

      # The id keeps rows with equal values from moving between pages.
      relation.left_joins(:car_model, :car_location).order(Arel.sql(order)).order(id: :asc)
    end

    def car_params
      params.require(:car).permit(
        :model_id,
        :location_id,
        :colour,
        :trim,
        :plaque_number,
        :reg_number,
        :car_reg_date,
        :forum_name,
        :unique_information,
      )
    end
  end
end
