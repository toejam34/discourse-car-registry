# frozen_string_literal: true

RSpec.describe CarRegistry::ClaimsController do
  fab!(:member) { Fabricate(:user, trust_level: TrustLevel[2], refresh_auto_groups: true) }
  fab!(:rival) { Fabricate(:user, refresh_auto_groups: true) }
  fab!(:admin)
  fab!(:car) do
    CarRegistry::CarRegistryEntry.create!(
      username: "unknown",
      plaque_number: "101",
      reg_number: "AB01 XYZ",
    )
  end

  before { SiteSetting.car_registry_enabled = true }

  def claim_as(user, message: nil)
    sign_in(user)
    post "/cars/#{car.id}/claim.json", params: { message: message }
  end

  def reviewable_for(user)
    ReviewableCarClaim.find_by(created_by: user)
  end

  def listed_car
    get "/cars.json"
    response.parsed_body["cars"].find { |entry| entry["id"] == car.id }
  end

  it "needs a signed-in member" do
    post "/cars/#{car.id}/claim.json"
    expect(response.status).to eq(403)
    expect(listed_car["can_claim"]).to eq(false)
  end

  it "waits for an admin, then hands over the car and tells the member" do
    sign_in(member)
    expect(listed_car["can_claim"]).to eq(true)

    claim_as(member, message: "Bought it in 2019")
    expect(response.status).to eq(200)
    expect(listed_car).to include("can_claim" => false, "claim_status" => "pending")
    expect(car.reload.user).to eq(nil)

    sign_in(admin)
    get "/review.json"
    listed = response.parsed_body["reviewables"].find { |r| r["type"] == "ReviewableCarClaim" }
    expect(listed["payload"]).to include("message" => "Bought it in 2019", "plaque_number" => "101")

    put "/review/#{listed["id"]}/perform/approve_claim.json?version=#{listed["version"]}"
    expect(response.status).to eq(200)
    expect(car.reload).to have_attributes(user: member, username: member.username)

    data = member.notifications.last.data_hash
    expect(data[:topic_title]).to include("approved", "#101")
    expect(data[:car_registry_search]).to eq(member.username)
  end

  it "leaves the car alone when rejected, and can't be claimed again" do
    claim_as(member)
    reviewable_for(member).perform(admin, :reject_claim)

    expect(car.reload.user).to eq(nil)
    expect(member.notifications.last.data_hash[:topic_title]).to include("not approved")

    claim_as(member)
    expect(response.status).to eq(422)
  end

  it "rejects the other claims when one is approved" do
    claim_as(member)
    claim_as(rival)
    reviewable_for(rival).perform(admin, :approve_claim)

    expect(car.reload.user).to eq(rival)
    expect(reviewable_for(member)).to be_rejected
  end

  it "refuses a car that already has an owner" do
    car.update!(user: rival)
    claim_as(member)
    expect(response.status).to eq(422)
  end

  it "can't be approved by a moderator" do
    claim_as(member)
    expect(Reviewable.viewable_by(Fabricate(:moderator))).not_to include(reviewable_for(member))
  end

  it "clears the review item when the car is removed" do
    claim_as(member)
    car.destroy!
    expect(reviewable_for(member)).to eq(nil)
    expect(CarRegistryClaim.count).to eq(0)
  end

  it "shows a member's cars on their profile" do
    car.update!(user: member)
    sign_in(rival)
    get "/u/#{member.username}.json"
    expect(response.parsed_body.dig("user", "registered_cars", 0)).to include(
      "id" => car.id,
      "plaque_number" => "101",
    )
  end

  it "reuses the usual spelling of a colour" do
    car.update!(colour: "Mars Red")
    other = CarRegistry::CarRegistryEntry.create!(username: "x", colour: " mars  RED ")
    expect(other.colour).to eq("Mars Red")
  end
end
