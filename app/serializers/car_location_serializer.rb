# frozen_string_literal: true

module ::CarRegistry
  class CarLocationSerializer < ::ApplicationSerializer
    attributes :id, :name, :position, :retired
  end
end

CarLocationSerializer = ::CarRegistry::CarLocationSerializer unless defined?(CarLocationSerializer)
