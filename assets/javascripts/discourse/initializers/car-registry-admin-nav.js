import { withPluginApi } from "discourse/lib/plugin-api";

const PLUGIN_ID = "discourse-car-registry";

export default {
  name: "car-registry-admin-nav",

  initialize(container) {
    if (!container.lookup("service:current-user")?.admin) {
      return;
    }

    withPluginApi((api) => {
      api.setAdminPluginIcon(PLUGIN_ID, "car");
      api.addAdminPluginConfigurationNav(PLUGIN_ID, [
        {
          label: "car_registry.choices.nav_title",
          route: "adminPlugins.show.discourse-car-registry-lists",
        },
      ]);
    });
  },
};
