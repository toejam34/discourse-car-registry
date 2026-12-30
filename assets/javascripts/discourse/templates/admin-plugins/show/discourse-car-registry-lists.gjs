import DBreadcrumbsItem from "discourse/ui-kit/d-breadcrumbs-item";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import { i18n } from "discourse-i18n";
import CarRegistryChoices from "../../../components/car-registry-choices.gjs";

export default <template>
  <DBreadcrumbsItem
    @label={{i18n "car_registry.choices.nav_title"}}
    @path="/admin/plugins/discourse-car-registry/lists"
  />

  <div class="car-registry-lists admin-detail">
    <DPageSubheader
      @descriptionLabel={{i18n "car_registry.choices.description"}}
      @titleLabel={{i18n "car_registry.choices.title"}}
    />
    <CarRegistryChoices @choices={{@model.models}} @kind="models" @ordered={{true}} />
    <CarRegistryChoices @choices={{@model.colours}} @kind="colours" />
    <CarRegistryChoices @choices={{@model.locations}} @kind="locations" @ordered={{true}} />
  </div>
</template>
