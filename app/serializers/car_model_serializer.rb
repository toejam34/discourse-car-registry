# frozen_string_literal: true

module ::CarRegistry
  class CarModelSerializer < ::ApplicationSerializer
    attributes :id, :name, :position, :retired
  end
end

CarModelSerializer = ::CarRegistry::CarModelSerializer unless defined?(CarModelSerializer)
