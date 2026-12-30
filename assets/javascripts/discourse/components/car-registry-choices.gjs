import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import DButton from "discourse/ui-kit/d-button";
import { i18n } from "discourse-i18n";

const helpKey = (kind) => `${kind}_help`;

// One of the lists an admin can change: models, colours or locations.
export default class CarRegistryChoices extends Component {
  @service dialog;

  @tracked choices = this.args.choices;
  @tracked newName = "";
  @tracked editingId = null;
  @tracked editedName = "";
  @tracked isSaving = false;

  label = (key) => i18n(`car_registry.choices.${key}`);

  get rows() {
    const last = this.choices.length - 1;
    return this.choices.map((choice, index) => ({
      ...choice,
      isEditing: choice.id === this.editingId,
      isFirst: this.isSaving || index === 0,
      isLast: this.isSaving || index === last,
    }));
  }

  // Every change answers with the whole list as it now stands.
  async send(type, path, data) {
    this.isSaving = true;
    try {
      const url = ["/admin/car-registry/choices", this.args.kind, path];
      const result = await ajax(`${url.filter(Boolean).join("/")}.json`, {
        type,
        data,
      });
      this.choices = result.choices;
      return true;
    } catch (error) {
      popupAjaxError(error);
      return false;
    } finally {
      this.isSaving = false;
    }
  }

  @action
  typeNewName(event) {
    this.newName = event.target.value;
  }

  @action
  async add(event) {
    event.preventDefault();
    if (!this.newName.trim() || this.isSaving) {
      return;
    }
    if (await this.send("POST", null, { name: this.newName })) {
      this.newName = "";
    }
  }

  @action
  startEditing(choice) {
    this.editingId = choice.id;
    this.editedName = choice.name;
  }

  @action
  stopEditing() {
    this.editingId = null;
  }

  @action
  typeEditedName(event) {
    this.editedName = event.target.value;
  }

  @action
  async rename(choice, event) {
    event.preventDefault();
    if (!this.editedName.trim() || this.isSaving) {
      return;
    }
    if (await this.send("PUT", choice.id, { name: this.editedName })) {
      this.stopEditing();
    }
  }

  @action
  toggleRetired(choice) {
    return this.send("PUT", choice.id, { retired: !choice.retired });
  }

  @action
  move(choice, step) {
    const ids = this.choices.map((c) => c.id);
    const from = ids.indexOf(choice.id);
    ids.splice(from + step, 0, ...ids.splice(from, 1));
    return this.send("PUT", "order", { ids });
  }

  @action
  remove(choice) {
    this.dialog.deleteConfirm({
      message: i18n("car_registry.choices.delete_confirm", {
        name: choice.name,
      }),
      didConfirm: () => this.send("DELETE", choice.id),
    });
  }

  <template>
    <section class="car-registry-choices" data-kind={{@kind}}>
      <h3>{{this.label @kind}}</h3>
      <p class="car-registry-help">{{this.label (helpKey @kind)}}</p>

      <form class="car-registry-choices__add" {{on "submit" this.add}}>
        <input
          aria-label={{this.label "add_placeholder"}}
          maxlength="100"
          placeholder={{this.label "add_placeholder"}}
          type="text"
          value={{this.newName}}
          {{on "input" this.typeNewName}}
        />
        <DButton
          class="btn-primary"
          type="submit"
          @disabled={{this.isSaving}}
          @icon="plus"
          @translatedLabel={{this.label "add"}}
        />
      </form>

      <ul class="car-registry-choices__list">
        {{#each this.rows key="id" as |choice|}}
          <li class={{if choice.retired "is-retired"}}>
            {{#if choice.isEditing}}
              <form
                class="car-registry-choices__rename"
                {{on "submit" (fn this.rename choice)}}
              >
                <input
                  aria-label={{i18n
                    "car_registry.choices.new_name"
                    name=choice.name
                  }}
                  maxlength="100"
                  type="text"
                  value={{this.editedName}}
                  {{on "input" this.typeEditedName}}
                />
                <DButton
                  class="btn-primary btn-small"
                  type="submit"
                  @disabled={{this.isSaving}}
                  @translatedLabel={{this.label "save"}}
                />
                <DButton
                  class="btn-flat btn-small"
                  @action={{this.stopEditing}}
                  @translatedLabel={{this.label "cancel"}}
                />
              </form>
            {{else}}
              <span class="car-registry-choices__name">
                {{choice.name}}
                {{#if choice.retired}}
                  <em>{{this.label "retired"}}</em>
                {{/if}}
              </span>
              <span class="car-registry-choices__cars">
                {{i18n "car_registry.choices.cars" count=choice.cars}}
              </span>
              <span class="car-registry-choices__buttons">
                {{#if @ordered}}
                  <DButton
                    class="btn-flat btn-small"
                    @action={{fn this.move choice -1}}
                    @disabled={{choice.isFirst}}
                    @icon="arrow-up"
                    @translatedTitle={{i18n
                      "car_registry.choices.move_up"
                      name=choice.name
                    }}
                  />
                  <DButton
                    class="btn-flat btn-small"
                    @action={{fn this.move choice 1}}
                    @disabled={{choice.isLast}}
                    @icon="arrow-down"
                    @translatedTitle={{i18n
                      "car_registry.choices.move_down"
                      name=choice.name
                    }}
                  />
                {{/if}}
                <DButton
                  class="btn-default btn-small"
                  @action={{fn this.startEditing choice}}
                  @disabled={{this.isSaving}}
                  @translatedLabel={{this.label "rename"}}
                />
                <DButton
                  class="btn-default btn-small"
                  @action={{fn this.toggleRetired choice}}
                  @disabled={{this.isSaving}}
                  @translatedLabel={{this.label
                    (if choice.retired "bring_back" "retire")
                  }}
                />
                {{#unless choice.cars}}
                  <DButton
                    class="btn-danger btn-small"
                    @action={{fn this.remove choice}}
                    @disabled={{this.isSaving}}
                    @icon="trash-can"
                    @translatedTitle={{this.label "delete"}}
                  />
                {{/unless}}
              </span>
            {{/if}}
          </li>
        {{else}}
          <li>{{this.label "empty"}}</li>
        {{/each}}
      </ul>
    </section>
  </template>
}
