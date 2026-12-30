import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import DButton from "discourse/components/d-button";
import icon from "discourse/ui-kit/helpers/d-icon";
import i18n from "discourse/helpers/i18n";
import CarOwner from "../components/car-owner";
import CarRegistrySortHeader from "../components/car-registry-sort-header";

// Ids arrive as numbers from the server and as text from the address bar.
const isSelected = (id, value) => String(id) === String(value ?? "");
const isOpen = (histories, car) => Boolean(histories[car.id]);
const historyId = (car) => `car-registry-history-${car.id}`;
const plaqueType = (car) => `car_registry.plaque_types.${car.plaque_type}`;
const columnLabel = (key) => `car_registry.columns.${key}`;

<template>
  <div class="car-registry-container wrap">
    <div class="car-registry-header">
      <h1>{{i18n "car_registry.title"}}</h1>
      <div class="car-registry-actions">
        {{#if @model.meta.can_use_old_register}}
          <DButton
            @translatedLabel={{i18n "car_registry.old_register.title"}}
            @icon="clock-rotate-left"
            @action={{@controller.openOldRegisterModal}}
            class="btn-default"
          />
        {{/if}}
        {{#if @controller.currentUser}}
          <DButton
            @translatedLabel={{i18n "car_registry.register_button"}}
            @icon="plus"
            @action={{@controller.openRegisterModal}}
            class="btn-primary"
          />
        {{/if}}
      </div>
    </div>

    <form
      class="car-registry-filters"
      role="search"
      {{on "submit" @controller.onSearchSubmit}}
    >
      <div class="car-registry-search">
        {{icon "magnifying-glass"}}
        {{! no-blur stops Discourse taking the cursor away when results load }}
        <input
          type="search"
          class="no-blur"
          value={{@controller.searchValue}}
          placeholder={{i18n "car_registry.filters.search_placeholder"}}
          aria-label={{i18n "car_registry.filters.search_label"}}
          enterkeyhint="search"
          autocomplete="off"
          {{on "input" @controller.onSearch}}
        />
      </div>

      <select
        class="car-registry-model"
        aria-label={{i18n "car_registry.columns.model"}}
        {{on "change" @controller.onModelChange}}
      >
        <option value="" selected={{isSelected "" @controller.model_id}}>
          {{i18n "car_registry.filters.all_models"}}
        </option>
        {{#each @model.meta.models as |carModel|}}
          <option
            value={{carModel.id}}
            selected={{isSelected carModel.id @controller.model_id}}
          >{{carModel.name}}</option>
        {{/each}}
      </select>

      <select
        class="car-registry-location"
        aria-label={{i18n "car_registry.columns.location"}}
        {{on "change" @controller.onLocationChange}}
      >
        <option value="" selected={{isSelected "" @controller.location_id}}>
          {{i18n "car_registry.filters.all_locations"}}
        </option>
        {{#each @model.meta.locations as |location|}}
          <option
            value={{location.id}}
            selected={{isSelected location.id @controller.location_id}}
          >{{location.name}}</option>
        {{/each}}
      </select>

      {{! Only shown on narrow screens, where the column headings are hidden }}
      <div class="car-registry-sort-picker">
        <select
          aria-label={{i18n "car_registry.sort.label"}}
          {{on "change" @controller.onSortChange}}
        >
          <option value="" selected={{isSelected "" @controller.sort}}>
            {{i18n "car_registry.sort.recent"}}
          </option>
          {{#each @controller.sortKeys as |key|}}
            <option value={{key}} selected={{isSelected key @controller.sort}}>
              {{i18n "car_registry.sort.by" column=(i18n (columnLabel key))}}
            </option>
          {{/each}}
        </select>
        <DButton
          @icon={{if @controller.isDescending "arrow-down" "arrow-up"}}
          @translatedTitle={{i18n
            (if
              @controller.isDescending
              "car_registry.sort.descending"
              "car_registry.sort.ascending"
            )
          }}
          @action={{@controller.toggleDirection}}
          @disabled={{isSelected "" @controller.sort}}
          class="btn-default"
        />
      </div>
    </form>

    <div class="car-registry-summary">
      <span aria-live="polite">
        {{i18n
          "car_registry.results"
          count=@controller.total
          total=@controller.formattedTotal
        }}
      </span>
      {{#if @controller.hasActiveFilters}}
        <DButton
          @translatedLabel={{i18n "car_registry.filters.reset"}}
          @icon="xmark"
          @action={{@controller.resetFilters}}
          class="btn-flat btn-small"
        />
      {{/if}}
    </div>

    <div class="car-registry-table-wrapper">
      <table class="car-registry-table">
        <thead>
          <tr>
            {{#each @controller.sortKeys as |key|}}
              <CarRegistrySortHeader
                @key={{key}}
                @sort={{@controller.sort}}
                @descending={{@controller.isDescending}}
                @onSort={{@controller.sortBy}}
              />
            {{/each}}
            <th scope="col" class="notes-heading">
              {{i18n "car_registry.columns.unique_info"}}
            </th>
            <th scope="col">
              <span class="sr-only">{{i18n "car_registry.columns.actions"}}</span>
            </th>
          </tr>
        </thead>
        <tbody>
          {{#each @model.cars as |car|}}
            <tr>
              <td class="member-col">
                <CarOwner
                  @car={{car}}
                  @onClaim={{@controller.openClaimModal}}
                />
                {{#if car.previous_owners.length}}
                  <DButton
                    @translatedLabel={{i18n
                      "car_registry.owners.previous"
                      count=car.previous_owners.length
                    }}
                    @icon={{if
                      (isOpen @controller.openHistories car)
                      "chevron-up"
                      "chevron-down"
                    }}
                    @action={{fn @controller.toggleHistory car}}
                    @ariaExpanded={{isOpen @controller.openHistories car}}
                    @ariaControls={{historyId car}}
                    class="btn-flat btn-small car-registry-history-toggle"
                  />
                {{/if}}
              </td>
              <td
                class="model-col {{unless car.model_name 'is-blank'}}"
                data-label={{i18n "car_registry.columns.model"}}
              ><strong>{{car.model_name}}</strong></td>
              <td
                class="colour-col {{unless car.colour 'is-blank'}}"
                data-label={{i18n "car_registry.columns.colour"}}
              >{{car.colour}}</td>
              <td
                class="trim-col {{unless car.trim 'is-blank'}}"
                data-label={{i18n "car_registry.columns.trim"}}
              >{{car.trim}}</td>
              <td
                class="location-col {{unless car.location_name 'is-blank'}}"
                data-label={{i18n "car_registry.columns.location"}}
              >{{car.location_name}}</td>
              <td
                class="plaque-col {{unless car.plaque_number 'is-blank'}}"
                data-label={{i18n "car_registry.columns.plaque"}}
              >{{car.plaque_number}}
                {{#if car.plaque_type}}
                  <span class="car-registry-plaque-type">
                    {{i18n (plaqueType car)}}
                  </span>
                {{/if}}
              </td>
              <td
                class="reg-col {{unless car.reg_number 'is-blank'}}"
                data-label={{i18n "car_registry.columns.reg_number"}}
              >{{car.reg_number}}</td>
              <td
                class="date-col {{unless car.car_reg_date_formatted 'is-blank'}}"
                data-label={{i18n "car_registry.columns.reg_date"}}
              >{{car.car_reg_date_formatted}}</td>
              <td
                class="name-col {{unless car.forum_name 'is-blank'}}"
                data-label={{i18n "car_registry.columns.forum_name"}}
              >{{car.forum_name}}</td>
              <td
                class="notes-col {{unless car.unique_information 'is-blank'}}"
                data-label={{i18n "car_registry.columns.unique_info"}}
                title={{car.unique_information}}
              ><span>{{car.unique_information}}</span></td>
              <td class="actions-col">
                {{#if car.can_edit}}
                  <DButton
                    @icon="pencil"
                    @translatedTitle={{i18n "car_registry.edit_button"}}
                    @action={{fn @controller.openEditModal car}}
                    class="btn-default btn-small"
                  />
                {{/if}}
              </td>
            </tr>
            {{#if (isOpen @controller.openHistories car)}}
              <tr class="car-registry-history">
                <td class="history-col" id={{historyId car}} colspan="11">
                  <h2>{{i18n "car_registry.owners.title"}}</h2>
                  <ol>
                    {{#each car.previous_owners as |owner|}}
                      <li>
                        <div class="car-registry-owner">
                          <CarOwner
                            @car={{owner}}
                            @isPrevious={{true}}
                            @onClaim={{@controller.openClaimModal}}
                          />
                          {{#if owner.can_edit}}
                            <DButton
                              @icon="pencil"
                              @translatedTitle={{i18n "car_registry.edit_button"}}
                              @action={{fn @controller.openEditModal owner}}
                              class="btn-default btn-small"
                            />
                          {{/if}}
                        </div>
                        {{#if owner.reg_number}}
                          <span class="car-registry-owner-reg">
                            {{owner.reg_number}}
                          </span>
                        {{/if}}
                        {{#if owner.unique_information}}
                          <p>{{owner.unique_information}}</p>
                        {{/if}}
                      </li>
                    {{/each}}
                  </ol>
                </td>
              </tr>
            {{/if}}
          {{else}}
            <tr>
              <td colspan="11" class="car-registry-empty">
                <p>{{i18n "car_registry.no_results"}}</p>
              </td>
            </tr>
          {{/each}}
        </tbody>
      </table>
    </div>

    <div class="car-registry-pagination">
      <DButton
        @icon="chevron-left"
        @translatedTitle={{i18n "car_registry.previous_page"}}
        @action={{@controller.previousPage}}
        @disabled={{@controller.isFirstPage}}
        class="btn-default"
      />

      <span class="page-indicator">
        {{i18n "car_registry.pagination" current=@controller.page total=@model.meta.total_pages}}
      </span>

      <DButton
        @icon="chevron-right"
        @translatedTitle={{i18n "car_registry.next_page"}}
        @action={{@controller.nextPage}}
        @disabled={{@controller.isLastPage}}
        class="btn-default"
      />
    </div>
  </div>
</template>
