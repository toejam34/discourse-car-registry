import { registerReviewableTypeLabel } from "discourse/components/reviewable/item";
import getURL from "discourse/lib/get-url";
import CustomNotification from "discourse/lib/notification-types/custom";
import { withPluginApi } from "discourse/lib/plugin-api";
import ProfileCars from "../components/profile-cars";
import ReviewableCarClaim from "../components/reviewable/car-claim";

export default {
  name: "car-registry",

  initialize() {
    withPluginApi((api) => {
      api.renderInOutlet("user-profile-primary", ProfileCars);

      api.registerReviewableComponent(
        "ReviewableCarClaim",
        () => ReviewableCarClaim
      );

      registerReviewableTypeLabel(
        "ReviewableCarClaim",
        "car_registry.claim.review_label"
      );

      api.replaceIcon("notification.car_registry.claim_approved", "car");
      api.replaceIcon("notification.car_registry.claim_rejected", "car");
      api.replaceIcon("notification.car_registry.new_owner", "car");

      // The "custom" type is shared with other plugins, so this only adds a
      // link to our own notifications.
      api.registerNotificationTypeRenderer(
        "custom",
        () =>
          class extends CustomNotification {
            get linkHref() {
              const search = this.notification.data.car_registry_search;
              return search
                ? getURL(`/cars?q=${encodeURIComponent(search)}`)
                : super.linkHref;
            }
          }
      );
    });
  },
};
