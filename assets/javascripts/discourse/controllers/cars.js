import { tracked } from "@glimmer/tracking";
import Controller from "@ember/controller";
import { action } from "@ember/object";
import { cancel } from "@ember/runloop";
import { service } from "@ember/service";
import discourseDebounce from "discourse/lib/debounce";
import AddEditCarModal from "../components/modal/add-edit-car-modal";
import CarHistoryModal from "../components/modal/car-history-modal";
import ClaimCarModal from "../components/modal/claim-car-modal";
import OldRegisterModal from "../components/modal/old-register-modal";

// Keys match SORTS in the Rails CarsController; labels are in client.en.yml.
const SORT_KEYS = [
  "user",
  "model",
  "colour",
  "trim",
  "location",
  "plaque",
  "reg_number",
  "reg_date",
  "forum_name",
];

export default class CarsController extends Controller {
  @service currentUser;
  @service modal;
  @service router;

  @tracked q = "";
  @tracked page = 1;
  @tracked model_id = "";
  @tracked location_id = "";
  @tracked sort = "";
  @tracked dir = "asc";
  @tracked searchValue = "";

  queryParams = ["q", "page", "model_id", "location_id", "sort", "dir"];
  sortKeys = SORT_KEYS;
  pendingSearch = null;

  get isFirstPage() {
    return Number(this.page) <= 1;
  }

  get isLastPage() {
    return Number(this.page) >= Number(this.model?.meta?.total_pages || 1);
  }

  get isDescending() {
    return this.dir === "desc";
  }

  get hasActiveFilters() {
    return Boolean(
      this.searchValue || this.model_id || this.location_id || this.sort
    );
  }

  get total() {
    return this.model?.meta?.total || 0;
  }

  get formattedTotal() {
    return this.total.toLocaleString();
  }

  // Shows a search that came from the address bar or the back button, without
  // overwriting anything still being typed.
  syncSearchBox() {
    if (!this.pendingSearch) {
      this.searchValue = this.q || "";
    }
  }

  // Any new search, filter or sort starts again from the first page.
  applyParams(queryParams) {
    this.cancelPendingSearch();
    this.router.transitionTo("cars", {
      queryParams: { q: this.searchValue, ...queryParams, page: 1 },
    });
  }

  cancelPendingSearch() {
    cancel(this.pendingSearch);
    this.pendingSearch = null;
  }

  applySearch() {
    this.pendingSearch = null;
    this.router.replaceWith("cars", {
      queryParams: { q: this.searchValue, page: 1 },
    });
  }

  @action
  onSearch(event) {
    this.searchValue = event.target.value;
    this.pendingSearch = discourseDebounce(this, this.applySearch, 400);
  }

  @action
  onSearchSubmit(event) {
    event.preventDefault();
    this.applyParams({});
    // Puts the phone keyboard away so the results can be seen.
    document.activeElement?.blur();
  }

  @action
  onModelChange(event) {
    this.applyParams({ model_id: event.target.value });
  }

  @action
  onLocationChange(event) {
    this.applyParams({ location_id: event.target.value });
  }

  @action
  onSortChange(event) {
    this.applyParams({ sort: event.target.value, dir: "asc" });
  }

  @action
  sortBy(key) {
    const reverse = this.sort === key && !this.isDescending;
    this.applyParams({ sort: key, dir: reverse ? "desc" : "asc" });
  }

  @action
  toggleDirection() {
    this.applyParams({ dir: this.isDescending ? "asc" : "desc" });
  }

  @action
  resetFilters() {
    this.searchValue = "";
    this.applyParams({ model_id: "", location_id: "", sort: "", dir: "asc" });
  }

  @action
  previousPage() {
    if (!this.isFirstPage) {
      this.router.transitionTo("cars", {
        queryParams: { page: Number(this.page) - 1 },
      });
    }
  }

  @action
  nextPage() {
    if (!this.isLastPage) {
      this.router.transitionTo("cars", {
        queryParams: { page: Number(this.page) + 1 },
      });
    }
  }

  @action
  openHistoryModal(car) {
    this.modal.show(CarHistoryModal, {
      model: { car, onClaim: this.openClaimModal, onEdit: this.openEditModal },
    });
  }

  @action
  openOldRegisterModal() {
    this.modal.show(OldRegisterModal, {
      model: { onSuccess: () => this.router.refresh() },
    });
  }

  @action
  openRegisterModal() {
    this.modal.show(AddEditCarModal, {
      model: {
        car: null,
        meta: this.model.meta,
        onSuccess: () => this.router.refresh(),
      },
    });
  }

  @action
  openClaimModal(car) {
    this.modal.show(ClaimCarModal, {
      model: { car, onSuccess: () => this.router.refresh() },
    });
  }

  @action
  openEditModal(car) {
    this.modal.show(AddEditCarModal, {
      model: {
        car,
        meta: this.model.meta,
        onSuccess: () => this.router.refresh(),
      },
    });
  }
}
