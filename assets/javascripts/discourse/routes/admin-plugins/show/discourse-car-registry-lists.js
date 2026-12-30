import { ajax } from "discourse/lib/ajax";
import DiscourseRoute from "discourse/routes/discourse";
import { i18n } from "discourse-i18n";

export default class AdminPluginsShowDiscourseCarRegistryListsRoute extends DiscourseRoute {
  model() {
    return ajax("/admin/car-registry/choices.json");
  }

  titleToken() {
    return i18n("car_registry.choices.title");
  }
}
