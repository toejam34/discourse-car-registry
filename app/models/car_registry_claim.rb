# frozen_string_literal: true

# A member saying that an entry with no owner is their car. An admin decides
# in the review queue, through ReviewableCarClaim. The class is not namespaced
# because the review page cannot load a target with "::" in its name.
class CarRegistryClaim < ::ActiveRecord::Base
  self.table_name = "car_registry_claims"

  MESSAGE_LENGTH = 1000

  belongs_to :entry, class_name: "::CarRegistry::CarRegistryEntry"
  belongs_to :user, class_name: "::User"

  enum :status, { pending: 0, approved: 1, rejected: 2 }

  validates :message, length: { maximum: MESSAGE_LENGTH }
  validates :user_id, uniqueness: { scope: :entry_id }

  def self.submit!(entry:, user:, message: nil)
    transaction do
      claim = create!(entry: entry, user: user, message: message.to_s.strip.presence)

      reviewable =
        ::ReviewableCarClaim.needs_review!(
          target: claim,
          created_by: user,
          potential_spam: false,
          payload: {
            message: claim.message,
            listed_as: entry.username,
            model: entry.car_model&.name,
            location: entry.car_location&.name,
            colour: entry.colour,
            plaque_number: entry.plaque_number,
            reg_number: entry.reg_number,
            notes: entry.unique_information,
          },
        )
      # Shown whatever the site's review priority threshold is.
      reviewable.update!(force_review: true)

      claim
    end
  end
end
