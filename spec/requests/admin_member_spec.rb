# frozen_string_literal: true

RSpec.describe CarRegistry::CarsController do
  fab!(:admin)
  fab!(:member, :user)
  fab!(:other, :user)

  before { SiteSetting.car_registry_enabled = true }

  def entry(**attrs)
    CarRegistry::CarRegistryEntry.create!(username: "Old Name", **attrs)
  end

  def last_entry
    CarRegistry::CarRegistryEntry.order(:id).last
  end

  context "when signed in as an admin" do
    before { sign_in(admin) }

    it "adds a car for another member, hidden from the start" do
      post "/cars.json",
           params: {
             member: member.username.upcase,
             car: {
               trim: "Gordini",
               reg_number: "SECRET 1",
               details_hidden: true,
             },
           }

      expect(response.status).to eq(200)
      expect(last_entry).to have_attributes(
        user_id: member.id,
        username: member.username,
        details_hidden: true,
      )

      reset! # signed out
      get "/cars.json"
      expect(response.body).not_to include("SECRET 1", member.username)
    end

    it "adds the car as the admin's own without a member" do
      post "/cars.json", params: { car: { trim: "Cup" } }
      expect(last_entry.user_id).to eq(admin.id)

      post "/cars.json", params: { member: "", car: { trim: "Cup" } }
      expect(last_entry.user_id).to eq(admin.id)
    end

    it "moves a car to another member" do
      car = entry(user: member, username: member.username)
      put "/cars/#{car.id}.json", params: { member: other.username, car: { trim: "Trophy" } }

      expect(response.status).to eq(200)
      expect(car.reload).to have_attributes(
        user_id: other.id,
        username: other.username,
        trim: "Trophy",
      )
    end

    it "leaves the member alone unless one is sent, and keeps the name when unlinking" do
      car = entry(user: member, username: member.username)
      put "/cars/#{car.id}.json", params: { car: { colour: "Red" } }
      expect(car.reload.user_id).to eq(member.id)

      put "/cars/#{car.id}.json", params: { member: "", car: { colour: "Red" } }
      expect(car.reload).to have_attributes(user_id: nil, username: member.username)
    end

    it "changes nothing when there's no such member" do
      car = entry
      put "/cars/#{car.id}.json", params: { member: "nobody_here", car: { trim: "Cup" } }
      expect(response.status).to eq(400)
      expect(car.reload).to have_attributes(username: "Old Name", trim: nil)

      expect {
        post "/cars.json", params: { member: "nobody_here", car: { trim: "Cup" } }
      }.not_to change { CarRegistry::CarRegistryEntry.count }
    end

    it "checks the new owner step against the chosen member" do
      model = CarRegistry::CarModel.create!(name: "Test Clio")
      car = entry(user: member, username: member.username, model_id: model.id, plaque_number: "256")
      data = { model_id: model.id, plaque_number: "256" }

      post "/cars.json", params: { member: member.username, new_owner_of: car.id, car: data }
      expect(response.status).to eq(422)

      post "/cars.json", params: { member: other.username, new_owner_of: car.id, car: data }
      expect(response.status).to eq(200)
      expect(last_entry).to have_attributes(user_id: other.id, car_id: car.id, owner_position: 1)
    end
  end

  it "ignores the member sent by anyone who isn't an admin" do
    [member, Fabricate(:moderator)].each do |person|
      sign_in(person)
      post "/cars.json", params: { member: other.username, car: { trim: "Cup" } }
      expect(last_entry.user_id).to eq(person.id)
    end

    sign_in(member)
    own = entry(user: member, username: member.username)
    put "/cars/#{own.id}.json", params: { member: other.username, car: { trim: "Cup" } }
    expect(own.reload.user_id).to eq(member.id)

    theirs = entry(user: other, username: other.username)
    put "/cars/#{theirs.id}.json", params: { member: member.username, car: { trim: "Cup" } }
    expect(response.status).to eq(403)
    expect(theirs.reload.user_id).to eq(other.id)
  end
end
