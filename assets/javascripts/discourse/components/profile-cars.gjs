import Component from "@glimmer/component";
import i18n from "discourse/helpers/i18n";
import getURL from "discourse/lib/get-url";
import icon from "discourse/ui-kit/helpers/d-icon";
import { carSummary } from "../lib/car-summary";

export default class ProfileCars extends Component {
  get cars() {
    const cars = this.args.outletArgs.model.registered_cars || [];

    return cars.map((car) => ({
      summary: carSummary(car),
      name: car.forum_name === car.username ? null : car.forum_name,
      previous: car.previous,
      url: getURL(`/cars?q=${encodeURIComponent(car.username)}`),
    }));
  }

  <template>
    {{#if this.cars.length}}
      <div class="car-registry-profile">
        <span class="car-registry-profile__label">
          {{icon "car"}}
          {{i18n "car_registry.profile" count=this.cars.length}}
        </span>
        <ul>
          {{#each this.cars as |car|}}
            <li>
              <a href={{car.url}}>{{car.summary}}</a>
              {{#if car.name}}<span>{{car.name}}</span>{{/if}}
              {{#if car.previous}}
                <span>{{i18n "car_registry.profile_previous"}}</span>
              {{/if}}
            </li>
          {{/each}}
        </ul>
      </div>
    {{/if}}
  </template>
}
