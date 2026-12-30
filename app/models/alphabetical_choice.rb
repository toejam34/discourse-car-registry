# frozen_string_literal: true

module ::CarRegistry
  # Keeps a list in alphabetical order as names are added and changed.
  module AlphabeticalChoice
    extend ActiveSupport::Concern

    included { after_save :sort_list, if: :saved_change_to_name? }

    class_methods do
      # Numbers sort by size, so "5 GT Turbo" comes before "19".
      def sort_key(name)
        name.downcase.scan(/\d+|\D+/).map { |part| part =~ /\A\d/ ? [0, part.to_i] : [1, part] }
      end
    end

    private

    def sort_list
      list = self.class.unscoped
      sorted = list.pluck(:id, :name).sort_by { |_, name| self.class.sort_key(name) }
      sorted.each.with_index(1) { |(id, _), i| list.where(id: id).update_all(position: i) }
    end
  end
end
