import Component from "@glimmer/component";
import { fn } from "@ember/helper";
import DButton from "discourse/components/d-button";
import icon from "discourse/ui-kit/helpers/d-icon";
import i18n from "discourse/helpers/i18n";
import { ownedDates } from "../lib/car-summary";

// Who an entry belongs to: name, dates owned, and the claim button.
export default class CarOwner extends Component {
  get dates() {
    return ownedDates(this.args.car);
  }

  get claimLabel() {
    return `car_registry.claim.${this.args.car.claim_status}`;
  }

  <template>
    {{#if @car.avatar_url}}
      <a href="/u/{{@car.username}}">
        <img src={{@car.avatar_url}} alt="" width="32" height="32" />
        <span>{{@car.username}}</span>
      </a>
    {{else if @car.details_visible}}
      <span>{{@car.username}}</span>
    {{else}}
      <span class="car-registry-hidden-owner">
        {{icon "lock"}}
        {{i18n "car_registry.owners.hidden"}}
      </span>
    {{/if}}
    {{#if this.dates}}
      <span class="car-registry-dates">{{this.dates}}</span>
    {{/if}}
    {{#if @car.details_hidden}}
      {{#if @car.details_visible}}
        <span class="car-registry-dates">
          {{icon "lock"}}
          {{i18n "car_registry.owners.hidden_from_others"}}
        </span>
      {{/if}}
    {{/if}}
    {{#if @car.can_claim}}
      <DButton
        @translatedLabel={{i18n
          (if @isPrevious "car_registry.claim.button_previous" "car_registry.claim.button")
        }}
        @action={{fn @onClaim @car}}
        class="btn-link car-registry-claim"
      />
    {{else if @car.claim_status}}
      <span class="car-registry-claim-status">{{i18n this.claimLabel}}</span>
    {{/if}}
  </template>
}
