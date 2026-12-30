# frozen_string_literal: true

RSpec.describe CarRegistry::CarsController do
  fab!(:admin)
  fab!(:member, :user)
  fab!(:buyer, :user)

  let!(:clio) { CarRegistry::CarModel.create!(name: "Clio V6 (255)") }

  before { SiteSetting.car_registry_enabled = true }

  def add_car(username, **attrs)
    CarRegistry::CarRegistryEntry.create!(username: username, model_id: clio.id, **attrs)
  end

  def cars(**params)
    get "/cars.json", params: params
    expect(response.status).to eq(200)
    response.parsed_body["cars"]
  end

  def register(car, **params)
    post "/cars.json", params: { car: { model_id: clio.id, **car }, **params }
    expect(response.status).to eq(200)
    response.parsed_body
  end

  def owners_of(car)
    [car["username"], *Array(car["previous_owners"]).map { |owner| owner["username"] }]
  end

  describe "a car with several owners" do
    before do
      first = add_car("first", plaque_number: "256", reg_number: "OLD 1")
      add_car("second", plaque_number: "256", car_id: first.id)
      first.update!(car_id: first.id, owner_position: 2)
      add_car("other", plaque_number: "7")
    end

    it "is listed once and found by any of its owners" do
      expect(cars.size).to eq(2)
      [{ q: "first" }, { q: "second" }, { q: "old 1" }].each do |search|
        expect(cars(**search).map { |car| owners_of(car) }).to eq([%w[second first]])
      end
    end

    it "goes back to the owner before when the latest is removed" do
      CarRegistry::CarRegistryEntry.find_by(username: "second").destroy!
      expect(owners_of(cars(q: "256").first)).to eq(%w[first])
    end
  end

  describe "adding a plaque that is already listed" do
    let!(:listed) do
      add_car("x", user: member, plaque_number: "0256", plaque_type: "uk", colour: "Blue")
    end

    before { sign_in(buyer) }

    it "asks first, then lists the new owner above the old one and tells them" do
      result = register({ plaque_number: "256" })
      expect(result["same_cars"].map { |car| car["id"] }).to eq([listed.id])
      expect(CarRegistry::CarRegistryEntry.count).to eq(1)

      register({ plaque_number: "256" }, new_owner_of: listed.id)
      expect(cars.map { |car| owners_of(car) }).to eq([[buyer.username, member.username]])
      expect(cars.first).to include("plaque_type" => "uk", "colour" => "Blue")
      expect(member.notifications.last.data_hash[:topic_title]).to include(buyer.username, "256")
    end

    it "keeps a different car separate" do
      register({ plaque_number: "256" }, different_car: true)
      expect(cars.size).to eq(2)
    end

    it "doesn't ask about the other plaque type, another number or no plaque" do
      register({ plaque_number: "256", plaque_type: "non_uk" })
      register({ plaque_number: "257" })
      register({ plaque_number: "" })
      expect(cars.size).to eq(4)
    end

    it "can't take over a car with another plaque, or one you already have" do
      post "/cars.json",
           params: {
             car: {
               model_id: clio.id,
               plaque_number: "9",
             },
             new_owner_of: listed.id,
           }
      expect(response.status).to eq(404)

      sign_in(member)
      post "/cars.json",
           params: {
             car: {
               model_id: clio.id,
               plaque_number: "256",
             },
             new_owner_of: listed.id,
           }
      expect(response.status).to eq(422)
      expect(CarRegistry::CarRegistryEntry.count).to eq(1)
    end
  end

  it "rejects a sold date before the owned from date" do
    sign_in(member)
    post "/cars.json", params: { car: { owned_from: "2020-02-01", sold_on: "2019-02-01" } }
    expect(response.status).to eq(422)
  end

  describe "hidden details" do
    let(:secrets) { ["SECRET 1", "Shed find", "my notes", member.username, "2011-05-06"] }

    before do
      add_car(
        "x",
        user: member,
        plaque_number: "42",
        colour: "Blue",
        reg_number: "SECRET 1",
        forum_name: "Shed find",
        unique_information: "my notes",
        owned_from: "2011-05-06",
        details_hidden: true,
      )
    end

    it "are left out for others, in lists, histories and same car checks" do
      sign_in(buyer)
      expect(cars.first).to include("colour" => "Blue", "plaque_number" => "42", "user_id" => nil)
      expect(response.body).not_to include(*secrets)

      result = register({ plaque_number: "42" })
      expect(response.body).not_to include(*secrets)

      register({ plaque_number: "42" }, new_owner_of: result["same_cars"].first["id"])
      expect(cars.first["previous_owners"].size).to eq(1)
      expect(response.body).not_to include(*secrets)
    end

    it "can't be found by searching or worked out from the sort order" do
      ["secret", "shed", "my notes", member.username].each { |q| expect(cars(q: q)).to be_empty }

      add_car("zz", reg_number: "Z", forum_name: "Z")
      %w[user reg_number forum_name].each do |sort|
        expect(cars(sort: sort).last["plaque_number"]).to eq("42")
      end
    end

    it "are still shown to the owner and admins" do
      [member, admin].each do |viewer|
        sign_in(viewer)
        expect(cars(q: "secret").first["reg_number"]).to eq("SECRET 1")
      end
    end

    it "keep the car off the owner's profile for others" do
      SiteSetting.hide_new_user_profiles = false
      { buyer => 0, member => 1, admin => 1 }.each do |viewer, count|
        sign_in(viewer)
        get "/u/#{member.username}.json"
        expect(response.parsed_body["user"]["registered_cars"].size).to eq(count)
      end
    end
  end
end
