import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import DButton from "discourse/components/d-button";
import DModal from "discourse/components/d-modal";
import DModalCancel from "discourse/components/d-modal-cancel";
import i18n from "discourse/helpers/i18n";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { carSummary } from "../../lib/car-summary";

export default class ClaimCarModal extends Component {
  @tracked message = "";
  @tracked isSaving = false;

  get summary() {
    return carSummary(this.args.model.car);
  }

  @action
  updateMessage(event) {
    this.message = event.target.value;
  }

  @action
  async submit() {
    this.isSaving = true;

    try {
      await ajax(`/cars/${this.args.model.car.id}/claim.json`, {
        type: "POST",
        data: { message: this.message },
      });
      this.args.model.onSuccess?.();
      this.args.closeModal();
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.isSaving = false;
    }
  }

  <template>
    <DModal
      @title={{i18n "car_registry.claim.title"}}
      @closeModal={{@closeModal}}
      class="claim-car-modal"
    >
      <:body>
        <p><strong>{{this.summary}}</strong></p>
        <p>{{i18n "car_registry.claim.explain"}}</p>
        <label for="claim-car-message">
          {{i18n "car_registry.claim.message_label"}}
        </label>
        <textarea
          id="claim-car-message"
          rows="4"
          maxlength="1000"
          placeholder={{i18n "car_registry.claim.message_placeholder"}}
          {{on "input" this.updateMessage}}
        ></textarea>
      </:body>
      <:footer>
        <DButton
          @translatedLabel={{i18n "car_registry.claim.submit"}}
          @action={{this.submit}}
          @disabled={{this.isSaving}}
          class="btn-primary"
        />
        <DModalCancel @close={{@closeModal}} />
      </:footer>
    </DModal>
  </template>
}
