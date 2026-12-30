# frozen_string_literal: true

RSpec.describe CarRegistry::Admin::ChoicesController do
  fab!(:admin)

  before { SiteSetting.car_registry_enabled = true }

  let(:url) { "/admin/car-registry/choices" }

  def add_car(**attrs)
    CarRegistry::CarRegistryEntry.create!(username: "someone", **attrs)
  end

  def names(list = response.parsed_body["choices"])
    list.map { |choice| choice["name"] }
  end

  it "is only for admins" do
    model = CarRegistry::CarModel.create!(name: "Clio")
    [nil, Fabricate(:user), Fabricate(:moderator)].each do |person|
      person ? sign_in(person) : reset!
      get "#{url}.json"
      expect(response.status).to eq(404)
      put "#{url}/models/#{model.id}.json", params: { name: "Changed" }
      expect(response.status).to eq(404)
      delete "#{url}/models/#{model.id}.json"
      expect(response.status).to eq(404)
    end
    expect(model.reload.name).to eq("Clio")
  end

  context "when signed in as an admin" do
    before { sign_in(admin) }

    it "opens the page directly" do
      get "/admin/plugins/discourse-car-registry/lists"
      expect(response.status).to eq(200)
    end

    it "adds to each list in order and refuses blanks and repeats" do
      %w[models locations].each do |kind|
        %w[Zeta Alpha].each { |name| post "#{url}/#{kind}.json", params: { name: name } }
        expect(names).to eq(%w[Alpha Zeta])

        post "#{url}/#{kind}.json", params: { name: " alpha " }
        expect(response.status).to eq(422)
        post "#{url}/#{kind}.json", params: { name: " " }
        expect(response.status).to eq(400)
      end

      %w[Zeta Alpha].each { |name| post "#{url}/colours.json", params: { name: name } }
      expect(names).to eq(%w[Alpha Zeta])

      get "/cars/meta.json"
      expect(response.parsed_body["colours"]).to eq(%w[Alpha Zeta])
    end

    it "carries a new name through to the cars" do
      model = CarRegistry::CarModel.create!(name: "Clio")
      car = add_car(model_id: model.id, colour: "Mars Red", updated_at: 1.week.ago)
      other = add_car(colour: "Blue")

      put "#{url}/models/#{model.id}.json", params: { name: "Clio V6" }
      colour = CarRegistry::CarColour.named("mars red")
      expect { put "#{url}/colours/#{colour.id}.json", params: { name: "Mars Red (NNP)" } }.not_to(
        change { car.reload.updated_at },
      )

      expect(car.reload.car_model.name).to eq("Clio V6")
      expect(car.colour).to eq("Mars Red (NNP)")
      expect(other.reload.colour).to eq("Blue")
    end

    it "keeps a retired choice on its cars but marks it as not on offer" do
      model = CarRegistry::CarModel.create!(name: "Clio")
      car = add_car(model_id: model.id, colour: "Red")
      put "#{url}/models/#{model.id}.json", params: { retired: true }
      put "#{url}/colours/#{CarRegistry::CarColour.named("red").id}.json", params: { retired: true }

      expect(car.reload).to have_attributes(model_id: model.id, colour: "Red")
      get "/cars/meta.json"
      expect(response.parsed_body["colours"]).to be_empty
      expect(response.parsed_body["models"]).to contain_exactly(
        include("name" => "Clio", "retired" => true),
      )
    end

    it "only deletes a choice no car uses" do
      model = CarRegistry::CarModel.create!(name: "Clio")
      location = CarRegistry::CarLocation.create!(name: "UK")
      car = add_car(model_id: model.id, location_id: location.id, colour: "Red")
      targets = {
        "models" => model,
        "locations" => location,
        "colours" => CarRegistry::CarColour.named("red"),
      }

      targets.each do |kind, choice|
        delete "#{url}/#{kind}/#{choice.id}.json"
        expect(response.status).to eq(422)
      end
      expect(car.reload).to have_attributes(
        model_id: model.id,
        location_id: location.id,
        colour: "Red",
      )

      car.destroy!
      targets.each do |kind, choice|
        delete "#{url}/#{kind}/#{choice.id}.json"
        expect(response.status).to eq(200)
        expect(choice.class.unscoped.exists?(choice.id)).to eq(false)
      end
    end

    it "keeps models in alphabetical order as they're added and renamed" do
      ["Clio V6", "19", "alpine GTA", "5 GT Turbo", "Megane 225", "Megane 3"].each do |name|
        post "#{url}/models.json", params: { name: name }
      end
      expect(names).to eq(["5 GT Turbo", "19", "alpine GTA", "Clio V6", "Megane 3", "Megane 225"])

      put "#{url}/models/#{CarRegistry::CarModel.find_by(name: "19").id}.json",
          params: {
            name: "Renault 19",
          }
      expect(names.last).to eq("Renault 19")
      expect(CarRegistry::CarModel.pluck(:name)).to eq(names)
    end

    it "counts the cars using each choice and ignores unknown lists" do
      add_car(colour: "Red")
      add_car(colour: "red")
      get "#{url}.json"
      expect(response.parsed_body["colours"]).to contain_exactly(
        include("name" => "Red", "cars" => 2),
      )

      post "#{url}/users.json", params: { name: "x" }
      expect(response.status).to eq(404)
    end
  end

  it "adds a colour a member types and reuses its spelling" do
    first = add_car(colour: "  Iliad   Blue ")
    second = add_car(colour: "ILIAD blue")

    expect([first.colour, second.colour]).to eq(["Iliad Blue", "Iliad Blue"])
    expect(CarRegistry::CarColour.pluck(:name)).to eq(["Iliad Blue"])
  end
end
