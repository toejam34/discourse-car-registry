import Component from "@glimmer/component";
import ReviewableCreatedBy from "discourse/components/reviewable/created-by";
import i18n from "discourse/helpers/i18n";

export default class ReviewableCarClaim extends Component {
  get rows() {
    const claim = this.args.reviewable.payload || {};

    return [
      ["claim.listed_as", claim.listed_as],
      ["columns.model", claim.model],
      ["columns.colour", claim.colour],
      ["columns.location", claim.location],
      ["columns.plaque", claim.plaque_number],
      ["columns.reg_number", claim.reg_number],
      ["columns.unique_info", claim.notes],
      ["claim.message", claim.message],
    ]
      .filter(([, value]) => value)
      .map(([key, value]) => ({ label: `car_registry.${key}`, value }));
  }

  <template>
    <div class="review-item__meta-content">
      <div class="review-item__meta-label">{{i18n "review.review_user"}}</div>
      <div class="review-item__meta-flagged-user">
        <ReviewableCreatedBy @user={{@reviewable.created_by}} />
      </div>
    </div>

    <div class="review-item__post">
      <dl class="car-registry-claim-details">
        {{#each this.rows as |row|}}
          <dt>{{i18n row.label}}</dt>
          <dd>{{row.value}}</dd>
        {{/each}}
      </dl>
      {{yield}}
    </div>
  </template>
}
