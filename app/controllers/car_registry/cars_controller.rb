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
        "car_registry_entries.plaque_type",
      ],
      "reg_number" => ["NULLIF(LOWER(TRIM(car_registry_entries.reg_number)), '')"],
      "reg_date" => ["car_registry_entries.car_reg_date"],
      "forum_name" => ["NULLIF(LOWER(TRIM(car_registry_entries.forum_name)), '')"],
    }.freeze

    # Sorting or searching on these must not give away a hidden owner's details.
    PRIVATE_SORTS = %w[user reg_number reg_date forum_name].freeze

    skip_before_action :check_xhr, only: %i[index meta]
    before_action :ensure_car_registry_enabled
    before_action :ensure_logged_in, only: %i[create update destroy]
    before_action :ensure_user_can_add, only: :create

    def index
      respond_to do |format|
        format.html { render "default/empty" }
        format.json do
          entries = ::CarRegistry::CarRegistryEntry.includes(:user, :car_model, :car_location)
          entries = apply_filters(entries.latest_owners)

          total_count = entries.count
          per_page = (params[:per_page].presence || 50).to_i.clamp(10, 100)
          total_pages = [(total_count.to_f / per_page).ceil, 1].max
          page = [params[:page].to_i, 1].max
          page = total_pages if page > total_pages

          entries = apply_sort(entries).offset((page - 1) * per_page).limit(per_page).to_a
          previous = previous_owners(entries)

          render json: {
                   cars:
                     serialize_data(
                       entries,
                       ::CarRegistry::CarRegistryEntrySerializer,
                       claims: own_claims(entries + previous.values.flatten),
                       previous_owners: previous,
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
               colours: ::CarRegistry::CarColour.where(retired: false).pluck(:name),
               can_use_old_register: current_user&.admin? && !::CarRegistry::OldRegister.applied?,
             }
    end

    def create
      entry = ::CarRegistry::CarRegistryEntry.new(car_params)
      entry.assign_owner(chosen_member || current_user)

      same_cars = entry.possible_same_cars.includes(:user, :car_model).order(:id)

      if params[:new_owner_of].present?
        previous = same_cars.find(params[:new_owner_of])
        if previous.owned_by?(entry.user)
          return render_json_error(I18n.t("car_registry.errors.already_owner"))
        end
        saved = entry.save_as_new_owner_of(previous)
        tell_previous_owner(previous, entry) if saved
      elsif params[:different_car].to_s != "true" && same_cars.exists?
        # Nothing is saved until the member says whether it's the same car.
        return(
          render json: {
                   same_cars:
                     serialize_data(
                       same_cars.limit(10),
                       ::CarRegistry::CarRegistryEntrySerializer,
                       claims: {
                       },
                     ),
                 }
        )
      else
        saved = entry.save
      end

      if saved
        render_serialized(entry, ::CarRegistry::CarRegistryEntrySerializer)
      else
        render_json_error(entry)
      end
    end

    def update
      entry = ::CarRegistry::CarRegistryEntry.find(params[:id])
      raise Discourse::InvalidAccess unless can_edit?(entry)

      entry.assign_attributes(car_params)
      entry.assign_owner(chosen_member) if choosing_member?

      if entry.save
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

    # Earlier owners of the listed cars, newest first, by the id of the latest.
    def previous_owners(entries)
      by_car = entries.select(&:car_id).index_by(&:car_id)
      return {} if by_car.empty?

      ::CarRegistry::CarRegistryEntry
        .includes(:user, :car_model, :car_location)
        .where(car_id: by_car.keys)
        .where("owner_position > 1")
        .order(:owner_position)
        .group_by { |entry| by_car[entry.car_id].id }
    end

    def tell_previous_owner(previous, entry)
      return if previous.user.nil?

      locale = previous.user.effective_locale
      car = [entry.car_model&.name, "##{entry.plaque_number}"].compact.join(" ")
      # A new owner who hides their details isn't named here either.
      key = entry.details_hidden ? "new_owner_hidden" : "new_owner"

      Notification.create!(
        notification_type: Notification.types[:custom],
        user_id: previous.user_id,
        data: {
          message: "car_registry.new_owner",
          title: "car_registry.title",
          display_username: I18n.t("car_registry.title", locale: locale),
          topic_title:
            I18n.t(
              "car_registry.notifications.#{key}",
              car: car,
              username: entry.username,
              locale: locale,
            ),
          car_registry_search: previous.username,
        }.to_json,
      )
    end

    # Only admins can say whose car it is. Anyone else's choice is ignored.
    def choosing_member?
      current_user.admin? && params.key?(:member)
    end

    def chosen_member
      return if !choosing_member? || params[:member].blank?

      ::User.human_users.find_by(username_lower: ::User.normalize_username(params[:member].to_s)) ||
        raise(Discourse::InvalidParameters.new(I18n.t("car_registry.errors.no_such_member")))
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
        visible = ::CarRegistry::CarRegistryEntry.details_visible_sql(current_user)
        found =
          ::CarRegistry::CarRegistryEntry.where(
            "LOWER(plaque_number) LIKE :q OR (#{visible} AND (LOWER(username) LIKE :q OR LOWER(reg_number) LIKE :q OR LOWER(forum_name) LIKE :q OR LOWER(unique_information) LIKE :q))",
            q: query,
          )
        # Finding any owner of a car, past or present, finds the car.
        relation =
          relation.where(id: found.select(:id)).or(
            relation.where(car_id: found.where.not(car_id: nil).select(:car_id)),
          )
      end

      relation
    end

    def apply_sort(relation)
      expressions = SORTS[params[:sort].to_s]
      return relation.order(updated_at: :desc, id: :desc) if expressions.blank?

      if PRIVATE_SORTS.include?(params[:sort].to_s)
        visible = ::CarRegistry::CarRegistryEntry.details_visible_sql(current_user)
        expressions = expressions.map { |sql| "CASE WHEN #{visible} THEN #{sql} END" }
      end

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
        :plaque_type,
        :owned_from,
        :sold_on,
        :details_hidden,
      )
    end
  end
end
