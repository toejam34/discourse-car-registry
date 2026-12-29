# frozen_string_literal: true

class ReviewableCarClaim < Reviewable
  include ReviewableActionBuilder

  def self.approval_style?
    true
  end

  def serializer
    ReviewableCarClaimSerializer
  end

  def claim
    @claim ||= target
  end

  # Reviewables usually hang off a post; this one does not.
  def post
    nil
  end

  def title_for_notification(_user)
    [
      payload["model"],
      payload["plaque_number"].presence&.then { |number| "##{number}" },
    ].compact.join(" ")
  end

  def build_combined_actions(actions, _guardian, _args)
    return unless pending?

    build_action(
      actions,
      :approve_claim,
      icon: "check",
      translation_prefix: "car_registry.reviewables.approve_claim",
    )
    build_action(
      actions,
      :reject_claim,
      icon: "xmark",
      translation_prefix: "car_registry.reviewables.reject_claim",
    )
  end

  def perform_approve_claim(performed_by, _args)
    entry = claim&.entry
    # The entry, the member or the free slot may have gone since the claim.
    return perform_reject_claim(performed_by, {}) if !claim&.user || !entry || entry.user

    entry.update!(user: claim.user)
    claim.approved!
    notify_claimant("claim_approved")
    reject_other_claims(performed_by)

    create_result(:success, :approved)
  end

  def perform_reject_claim(_performed_by, _args)
    if claim
      claim.rejected!
      notify_claimant("claim_rejected")
    end

    create_result(:success, :rejected)
  end

  private

  def reject_other_claims(performed_by)
    others = CarRegistryClaim.pending.where(entry_id: claim.entry_id).where.not(id: claim.id)
    self
      .class
      .pending
      .where(target_type: "CarRegistryClaim", target_id: others.select(:id))
      .each { |reviewable| reviewable.perform(performed_by, :reject_claim) }
  end

  def notify_claimant(key)
    return if !claim.user || !claim.entry

    locale = claim.user.effective_locale

    Notification.create!(
      notification_type: Notification.types[:custom],
      user_id: claim.user_id,
      data: {
        message: "car_registry.#{key}",
        title: "car_registry.title",
        display_username: I18n.t("car_registry.title", locale: locale),
        topic_title:
          I18n.t(
            "car_registry.notifications.#{key}",
            car: title_for_notification(claim.user),
            locale: locale,
          ),
        car_registry_search: claim.entry.reload.username,
      }.to_json,
    )
  end
end
