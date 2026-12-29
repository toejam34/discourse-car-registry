# frozen_string_literal: true

class ReviewableCarClaimSerializer < ReviewableSerializer
  payload_attributes :message,
                     :listed_as,
                     :model,
                     :location,
                     :colour,
                     :plaque_number,
                     :reg_number,
                     :notes

  def created_from_flag?
    false
  end
end
