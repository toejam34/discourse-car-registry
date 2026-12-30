import { fn, hash } from "@ember/helper";
import { on } from "@ember/modifier";
import Component from "@glimmer/component";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { tracked } from "@glimmer/tracking";
import DButton from "discourse/components/d-button";
import DModal from "discourse/components/d-modal";
import DModalCancel from "discourse/components/d-modal-cancel";
import i18n from "discourse/helpers/i18n";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import UserChooser from "discourse/select-kit/components/user-chooser";
import { carSummary } from "../../lib/car-summary";

// Ids can be numbers or text depending on whether they were just picked.
const isSelected = (id, value) => String(id) === String(value ?? "");

export default class AddEditCarModal extends Component {
  @service currentUser;

  // Empty when the car isn't linked to a member. Only admins can change it.
  @tracked member = this.args.model?.car?.user_id
    ? [this.args.model.car.username]
    : [];
  memberChanged = false;
  @tracked modelId = this.args.model?.car?.model_id ?? "";
  @tracked locationId = this.args.model?.car?.location_id ?? "";
  @tracked colour = this.args.model?.car?.colour ?? "";
  @tracked trim = this.args.model?.car?.trim ?? "";
  @tracked plaqueNumber = this.args.model?.car?.plaque_number ?? "";
  @tracked regNumber = this.args.model?.car?.reg_number ?? "";
  @tracked carRegDate = this.args.model?.car?.car_reg_date?.slice(0, 10) ?? "";
  @tracked forumName = this.args.model?.car?.forum_name ?? "";
  @tracked uniqueInformation = this.args.model?.car?.unique_information ?? "";
  @tracked plaqueType = this.args.model?.car?.plaque_type ?? "";
  @tracked ownedFrom = this.args.model?.car?.owned_from ?? "";
  @tracked soldOn = this.args.model?.car?.sold_on ?? "";
  @tracked detailsHidden = this.args.model?.car?.details_hidden ?? false;
  // Cars already listed with this plaque, once the server has found some.
  @tracked sameCars = null;
  @tracked isSaving = false;
  @tracked errorMessage = "";

  get isEditing() {
    return Boolean(this.args.model?.car?.id);
  }

  get memberHelp() {
    const car = this.args.model?.car;
    if (!this.isEditing) {
      return i18n("car_registry.modal.member_help_new");
    }
    return this.member.length
      ? i18n("car_registry.modal.member_help_edit")
      : i18n("car_registry.modal.member_help_unlinked", { name: car.username });
  }

  get titleKey() {
    if (this.sameCars) {
      return "car_registry.same_car.title";
    }
    return this.isEditing
      ? "car_registry.modal.title_edit"
      : "car_registry.modal.title_new";
  }

  get models() {
    return this.offered("models", this.args.model?.car?.model_id);
  }

  get locations() {
    return this.offered("locations", this.args.model?.car?.location_id);
  }

  // Retired choices are left out, except the one this car already has.
  offered(list, current) {
    return (this.args.model?.meta?.[list] || []).filter(
      (choice) => !choice.retired || choice.id === current
    );
  }

  get colours() {
    return this.args.model?.meta?.colours || [];
  }

  <template>
    <DModal
      @title={{i18n this.titleKey}}
      @flash={{this.errorMessage}}
      @closeModal={{@closeModal}}
      class="add-edit-car-modal"
    >
      <:body>
        {{#if this.sameCars}}
          <p>{{i18n "car_registry.same_car.explain"}}</p>
          <ul class="car-registry-same-cars">
            {{#each this.sameCars as |car|}}
              <li>
                <div>
                  <strong>{{carSummary car}}</strong>
                  <span>
                    {{#if car.username}}
                      {{i18n "car_registry.same_car.listed_as" name=car.username}}
                    {{else}}
                      {{i18n "car_registry.owners.hidden"}}
                    {{/if}}
                    {{car.reg_number}}
                  </span>
                </div>
                <DButton
                  @translatedLabel={{i18n "car_registry.same_car.new_owner"}}
                  @action={{fn this.saveAsNewOwner car}}
                  @disabled={{this.isSaving}}
                  class="btn-primary"
                />
              </li>
            {{/each}}
          </ul>
        {{else}}
        <div class="form-horizontal">
          {{#if this.currentUser.admin}}
            <div class="control-group car-registry-member">
              <label>{{i18n "car_registry.modal.member_label"}}</label>
              <UserChooser
                @value={{this.member}}
                @onChange={{this.updateMember}}
                @options={{hash maximum=1 excludeCurrentUser=false}}
              />
              <p class="car-registry-help">{{this.memberHelp}}</p>
            </div>
          {{/if}}

          <div class="control-group">
            <label>{{i18n "car_registry.modal.model_label"}}</label>
            <select class="form-control" {{on "change" this.updateModelId}}>
              <option value="" selected={{isSelected "" this.modelId}}>{{i18n "car_registry.modal.no_model"}}</option>
              {{#each this.models as |model|}}
                <option value={{model.id}} selected={{isSelected model.id this.modelId}}>{{model.name}}</option>
              {{/each}}
            </select>
          </div>

          <div class="control-group">
            <label>{{i18n "car_registry.modal.location_label"}}</label>
            <select class="form-control" {{on "change" this.updateLocationId}}>
              <option value="" selected={{isSelected "" this.locationId}}>{{i18n "car_registry.modal.no_location"}}</option>
              {{#each this.locations as |location|}}
                <option value={{location.id}} selected={{isSelected location.id this.locationId}}>{{location.name}}</option>
              {{/each}}
            </select>
          </div>

          <div class="control-group">
            <label>{{i18n "car_registry.modal.colour_label"}}</label>
            <input class="form-control" list="car-registry-colours" value={{this.colour}} {{on "input" this.updateColour}} />
            <datalist id="car-registry-colours">
              {{#each this.colours as |colour|}}
                <option value={{colour}}></option>
              {{/each}}
            </datalist>
          </div>

          <div class="control-group">
            <label>{{i18n "car_registry.modal.trim_label"}}</label>
            <input class="form-control" value={{this.trim}} {{on "input" this.updateTrim}} />
          </div>

          <div class="control-group">
            <label>{{i18n "car_registry.modal.plaque_label"}}</label>
            <input class="form-control" value={{this.plaqueNumber}} {{on "input" this.updatePlaqueNumber}} />
          </div>

          <div class="control-group">
            <label for="car-plaque-type">{{i18n "car_registry.modal.plaque_type_label"}}</label>
            <select id="car-plaque-type" class="form-control" {{on "change" this.updatePlaqueType}}>
              <option value="" selected={{isSelected "" this.plaqueType}}>{{i18n "car_registry.modal.no_plaque_type"}}</option>
              <option value="uk" selected={{isSelected "uk" this.plaqueType}}>{{i18n "car_registry.plaque_types.uk"}}</option>
              <option value="non_uk" selected={{isSelected "non_uk" this.plaqueType}}>{{i18n "car_registry.plaque_types.non_uk"}}</option>
            </select>
          </div>

          <div class="control-group">
            <label>{{i18n "car_registry.modal.reg_number_label"}}</label>
            <input class="form-control" value={{this.regNumber}} {{on "input" this.updateRegNumber}} />
          </div>

          <div class="control-group">
            <label>{{i18n "car_registry.modal.reg_date_label"}}</label>
            <input type="date" class="form-control" value={{this.carRegDate}} {{on "input" this.updateCarRegDate}} />
          </div>

          <div class="control-group">
            <label>{{i18n "car_registry.modal.forum_name_label"}}</label>
            <input class="form-control" value={{this.forumName}} {{on "input" this.updateForumName}} />
          </div>

          <div class="control-group">
            <label>{{i18n "car_registry.modal.unique_info_label"}}</label>
            <textarea class="form-control" rows="5" {{on "input" this.updateUniqueInformation}}>{{this.uniqueInformation}}</textarea>
          </div>

          <div class="control-group car-registry-date-pair">
            <div>
              <label for="car-owned-from">{{i18n "car_registry.modal.owned_from_label"}}</label>
              <input id="car-owned-from" type="date" class="form-control" value={{this.ownedFrom}} {{on "input" this.updateOwnedFrom}} />
            </div>
            <div>
              <label for="car-sold-on">{{i18n "car_registry.modal.sold_on_label"}}</label>
              <input id="car-sold-on" type="date" class="form-control" value={{this.soldOn}} {{on "input" this.updateSoldOn}} />
            </div>
          </div>

          <div class="control-group">
            <label class="checkbox-label">
              <input type="checkbox" checked={{this.detailsHidden}} {{on "change" this.updateDetailsHidden}} />
              {{if this.currentUser.admin (i18n "car_registry.modal.hide_label_admin") (i18n "car_registry.modal.hide_label")}}
            </label>
            <p class="car-registry-help">{{if this.currentUser.admin (i18n "car_registry.modal.hide_help_admin") (i18n "car_registry.modal.hide_help")}}</p>
          </div>
        </div>
        {{/if}}
      </:body>

      <:footer>
        {{#if this.isEditing}}
          <DButton
            @translatedLabel={{i18n "car_registry.modal.delete_button"}}
            @action={{this.remove}}
            @disabled={{this.isSaving}}
            class="btn-danger"
          />
        {{/if}}
        {{#if this.sameCars}}
          <DButton
            @translatedLabel={{i18n "car_registry.same_car.different"}}
            @action={{this.saveAsDifferentCar}}
            @disabled={{this.isSaving}}
            class="btn-default"
          />
          <DButton
            @translatedLabel={{i18n "car_registry.same_car.back"}}
            @action={{this.goBack}}
            class="btn-flat"
          />
        {{else}}
          <DModalCancel @close={{@closeModal}} />
          <DButton
            @translatedLabel={{i18n "car_registry.modal.save_button"}}
            @action={{this.save}}
            @disabled={{this.isSaving}}
            class="btn-primary"
          />
        {{/if}}
      </:footer>
    </DModal>
  </template>

  @action
  updateMember(usernames) {
    this.member = usernames;
    this.memberChanged = true;
  }
  @action
  updateModelId(event) { this.modelId = event.target.value; }
  @action
  updateLocationId(event) { this.locationId = event.target.value; }
  @action
  updateColour(event) { this.colour = event.target.value; }
  @action
  updateTrim(event) { this.trim = event.target.value; }
  @action
  updatePlaqueNumber(event) { this.plaqueNumber = event.target.value; }
  @action
  updateRegNumber(event) { this.regNumber = event.target.value; }
  @action
  updateCarRegDate(event) { this.carRegDate = event.target.value; }
  @action
  updateForumName(event) { this.forumName = event.target.value; }
  @action
  updateUniqueInformation(event) { this.uniqueInformation = event.target.value; }
  @action
  updatePlaqueType(event) { this.plaqueType = event.target.value; }
  @action
  updateOwnedFrom(event) { this.ownedFrom = event.target.value; }
  @action
  updateSoldOn(event) { this.soldOn = event.target.value; }
  @action
  updateDetailsHidden(event) { this.detailsHidden = event.target.checked; }

  buildPayload(extra) {
    return {
      ...extra,
      ...(this.memberChanged ? { member: this.member[0] ?? "" } : {}),
      car: {
        model_id: this.modelId || null,
        location_id: this.locationId || null,
        colour: this.colour,
        trim: this.trim,
        plaque_number: this.plaqueNumber,
        reg_number: this.regNumber,
        car_reg_date: this.carRegDate || null,
        forum_name: this.forumName,
        unique_information: this.uniqueInformation,
        plaque_type: this.plaqueType,
        owned_from: this.ownedFrom || null,
        sold_on: this.soldOn || null,
        details_hidden: this.detailsHidden,
      },
    };
  }

  @action
  save() {
    return this.send();
  }

  @action
  saveAsNewOwner(car) {
    return this.send({ new_owner_of: car.id });
  }

  @action
  saveAsDifferentCar() {
    return this.send({ different_car: true });
  }

  @action
  goBack() {
    this.sameCars = null;
  }

  async send(extra) {
    this.isSaving = true;
    this.errorMessage = "";

    try {
      const id = this.args.model?.car?.id;
      const result = await ajax(id ? `/cars/${id}.json` : "/cars.json", {
        type: id ? "PUT" : "POST",
        data: this.buildPayload(extra),
      });

      if (result.same_cars) {
        this.sameCars = result.same_cars;
        return;
      }

      this.args.model?.onSuccess?.();
      this.args.closeModal();
    } catch (error) {
      popupAjaxError(error);
      this.errorMessage = error?.message || "Unable to save this vehicle.";
    } finally {
      this.isSaving = false;
    }
  }

  @action
  async remove() {
    if (!window.confirm("Are you sure you want to remove this vehicle from the registry?")) {
      return;
    }

    this.isSaving = true;
    this.errorMessage = "";

    try {
      await ajax(`/cars/${this.args.model.car.id}.json`, { type: "DELETE" });
      this.args.model?.onSuccess?.();
      this.args.closeModal();
    } catch (error) {
      popupAjaxError(error);
      this.errorMessage = error?.message || "Unable to remove this vehicle.";
    } finally {
      this.isSaving = false;
    }
  }
}
