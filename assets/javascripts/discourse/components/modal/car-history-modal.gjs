import Component from "@glimmer/component";
import { fn } from "@ember/helper";
import DButton from "discourse/components/d-button";
import DModal from "discourse/components/d-modal";
import i18n from "discourse/helpers/i18n";
import { carSummary } from "../../lib/car-summary";
import CarOwner from "../car-owner";

// Everyone who has had one car, latest first, as a timeline.
export default class CarHistoryModal extends Component {
  get car() {
    return this.args.model.car;
  }

  get owners() {
    const cars = [this.car, ...this.car.previous_owners];

    return cars.map((car, index) => ({
      car,
      isLatest: index === 0,
      label: this.labelFor(index, cars.length),
      isUnknown:
        car.details_visible && car.username?.toLowerCase() === "unknown",
    }));
  }

  labelFor(index, count) {
    if (index === 0) {
      return "car_registry.history.latest";
    }
    return index === count - 1
      ? "car_registry.history.earliest"
      : "car_registry.history.earlier";
  }

  <template>
    <DModal
      @title={{i18n "car_registry.history.title"}}
      @subtitle={{carSummary this.car}}
      @closeModal={{@closeModal}}
      class="car-history-modal"
    >
      <:body>
        <ol class="car-history">
          {{#each this.owners as |owner|}}
            <li
              class="car-history__owner
                {{if owner.isLatest 'is-latest'}}
                {{if owner.isUnknown 'is-unknown'}}"
            >
              <span class="car-history__label">{{i18n owner.label}}</span>
              <div class="car-registry-owner">
                <CarOwner
                  @car={{owner.car}}
                  @isPrevious={{if owner.isLatest false true}}
                  @onClaim={{@model.onClaim}}
                />
                {{#if owner.car.can_edit}}
                  <DButton
                    @icon="pencil"
                    @translatedTitle={{i18n "car_registry.edit_button"}}
                    @action={{fn @model.onEdit owner.car}}
                    class="btn-default btn-small"
                  />
                {{/if}}
              </div>
              {{#if owner.car.reg_number}}
                <span class="car-history__reg">{{owner.car.reg_number}}</span>
              {{/if}}
              {{#if owner.car.unique_information}}
                <p>{{owner.car.unique_information}}</p>
              {{/if}}
            </li>
          {{/each}}
        </ol>
      </:body>
    </DModal>
  </template>
}
