import Component from "@glimmer/component";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import icon from "discourse/ui-kit/helpers/d-icon";
import i18n from "discourse/helpers/i18n";

export default class CarRegistrySortHeader extends Component {
  get isActive() {
    return this.args.sort === this.args.key;
  }

  get ariaSort() {
    if (!this.isActive) {
      return "none";
    }
    return this.args.descending ? "descending" : "ascending";
  }

  get iconName() {
    if (!this.isActive) {
      return "sort";
    }
    return this.args.descending ? "arrow-down" : "arrow-up";
  }

  get labelKey() {
    return `car_registry.columns.${this.args.key}`;
  }

  <template>
    <th scope="col" class="{{@key}}-heading" aria-sort={{this.ariaSort}}>
      <button
        type="button"
        class="car-registry-sort no-blur {{if this.isActive 'is-active'}}"
        {{on "click" (fn @onSort @key)}}
      >
        {{i18n this.labelKey}}
        {{icon this.iconName}}
      </button>
    </th>
  </template>
}
