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

const LISTS = ["missing", "newer", "joined", "unclear", "hidden_by_admin"];

// Admins only. Checks the old forum's register against the entries here, shows
// what doesn't line up, and only then brings the missing details in.
export default class OldRegisterModal extends Component {
  @tracked file = null;
  @tracked report = null;
  @tracked applied = false;
  @tracked isWorking = false;

  get cannotCheck() {
    return !this.file || this.isWorking;
  }

  get summary() {
    const report = this.report;

    return [
      ["matched", { count: report.matched, total: report.old_total }],
      ["plaque_types", report.plaque_types],
      [
        "shared",
        { cars: report.shared_cars, entries: report.shared_entries },
      ],
      ["hidden", { count: report.hidden }],
      ["dates", { count: report.dates }],
    ].map(([key, values]) => ({
      key: `car_registry.old_register.summary.${key}`,
      values,
    }));
  }

  get differences() {
    return LISTS.map((key) => ({
      title: `car_registry.old_register.lists.${key}`,
      rows: this.report[key].map((car) => ({
        plaque: car.plaque,
        type: car.plaque_type
          ? `car_registry.plaque_types.${car.plaque_type}`
          : null,
        model: car.model,
        text: [car.name, car.reg, car.notes].filter(Boolean).join(" · "),
      })),
    })).filter(({ rows }) => rows.length);
  }

  @action
  pickFile(event) {
    this.file = event.target.files[0];
    this.report = null;
  }

  async send(apply) {
    this.isWorking = true;

    const data = new FormData();
    data.append("file", this.file);
    data.append("apply", apply);

    try {
      const result = await ajax("/cars/old-register.json", {
        type: "POST",
        data,
        processData: false,
        contentType: false,
      });
      this.report = result.report;
      this.applied = result.applied;
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.isWorking = false;
    }
  }

  // Refreshing the list also closes any open window, so it waits until here.
  @action
  close() {
    this.args.closeModal();
    if (this.applied) {
      this.args.model.onSuccess?.();
    }
  }

  @action
  check() {
    return this.send(false);
  }

  @action
  apply() {
    return this.send(true);
  }

  <template>
    <DModal
      @title={{i18n "car_registry.old_register.title"}}
      @closeModal={{this.close}}
      class="old-register-modal"
    >
      <:body>
        {{#if this.applied}}
          <p><strong>{{i18n "car_registry.old_register.done"}}</strong></p>
        {{else}}
          <p>{{i18n "car_registry.old_register.explain"}}</p>
          <input
            type="file"
            accept=".sql"
            aria-label={{i18n "car_registry.old_register.file"}}
            {{on "change" this.pickFile}}
          />
        {{/if}}

        {{#if this.report}}
          <ul class="old-register-summary">
            {{#each this.summary as |line|}}
              <li>{{i18n line.key line.values}}</li>
            {{/each}}
          </ul>
          {{#each this.differences as |list|}}
            <details>
              <summary>{{i18n list.title}} ({{list.rows.length}})</summary>
              <ul>
                {{#each list.rows as |row|}}
                  <li>
                    <strong>
                      {{row.model}}
                      #{{row.plaque}}
                      {{#if row.type}}{{i18n row.type}}{{/if}}
                    </strong>
                    {{row.text}}
                  </li>
                {{/each}}
              </ul>
            </details>
          {{/each}}
        {{/if}}
      </:body>
      <:footer>
        {{#if this.applied}}
          <DButton
            @translatedLabel={{i18n "car_registry.old_register.close"}}
            @action={{this.close}}
            class="btn-primary"
          />
        {{else}}
          {{#if this.report}}
            <DButton
              @translatedLabel={{i18n "car_registry.old_register.apply"}}
              @action={{this.apply}}
              @isLoading={{this.isWorking}}
              class="btn-primary"
            />
          {{else}}
            <DButton
              @translatedLabel={{i18n "car_registry.old_register.check"}}
              @action={{this.check}}
              @isLoading={{this.isWorking}}
              @disabled={{this.cannotCheck}}
              class="btn-primary"
            />
          {{/if}}
          <DModalCancel @close={{this.close}} />
        {{/if}}
      </:footer>
    </DModal>
  </template>
}
