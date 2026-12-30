# frozen_string_literal: true

module ::CarRegistry
  module Admin
    # The models, locations and colours the registry offers.
    class ChoicesController < ::Admin::AdminController
      requires_plugin ::CarRegistry::PLUGIN_NAME

      LISTS = {
        "models" => "::CarRegistry::CarModel",
        "colours" => "::CarRegistry::CarColour",
        "locations" => "::CarRegistry::CarLocation",
      }.freeze

      def index
        render json: LISTS.keys.index_with { |kind| choices(kind) }
      end

      def create
        choice = list.new(name: params.require(:name))
        finish(choice.save, choice)
      end

      def update
        choice = list.find(params[:id])
        finish(choice.update(params.permit(:name, :retired)), choice)
      end

      def destroy
        choice = list.find(params[:id])
        finish(choice.destroy, choice)
      end

      private

      def list
        @list ||= LISTS.fetch(params[:kind]) { raise Discourse::NotFound }.constantize
      end

      def finish(saved, choice)
        return render_json_error(choice) if !saved

        render json: { choices: choices(params[:kind]) }
      end

      def choices(kind)
        model = LISTS[kind].constantize
        counts = model.entry_counts
        model.all.map do |choice|
          key = kind == "colours" ? choice.name.downcase : choice.id
          { id: choice.id, name: choice.name, retired: choice.retired, cars: counts[key].to_i }
        end
      end
    end
  end
end
