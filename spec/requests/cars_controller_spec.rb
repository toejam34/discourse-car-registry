# frozen_string_literal: true

RSpec.describe CarRegistry::CarsController do
  before { SiteSetting.car_registry_enabled = true }

  def add_car(username, **attrs)
    CarRegistry::CarRegistryEntry.create!(username: username, **attrs)
  end

  def members(**params)
    get "/cars.json", params: params
    expect(response.status).to eq(200)
    response.parsed_body["cars"].map { |car| car["username"] }
  end

  it "sorts plaques by number, with unknown plaques last both ways" do
    {
      "a" => "10",
      "b" => "9",
      "c" => "0",
      "d" => "",
      "e" => "0001",
      "f" => "TBC",
    }.each { |name, plaque| add_car(name, plaque_number: plaque) }

    expect(members(sort: "plaque").first(3)).to eq(%w[e b a])
    expect(members(sort: "plaque", dir: "desc").first(3)).to eq(%w[a b e])
  end

  it "sorts members A to Z whatever the case, with unknown last both ways" do
    %w[bob Unknown Zed Adey].each { |name| add_car(name) }

    expect(members(sort: "user")).to eq(%w[Adey bob Zed Unknown])
    expect(members(sort: "user", dir: "desc")).to eq(%w[Zed bob Adey Unknown])
  end

  it "sorts by model name and keeps the search" do
    clio = CarRegistry::CarModel.create!(name: "Test Clio", position: 2)
    turbo = CarRegistry::CarModel.create!(name: "Test 5 GT", position: 1)
    add_car("one", model_id: clio.id, colour: "Red", reg_number: "MATCH1")
    add_car("two", model_id: turbo.id, colour: "Blue", reg_number: "MATCH2")
    add_car("three", reg_number: "OTHER")

    expect(members(sort: "model", q: "match")).to eq(%w[two one])
  end

  it "accepts every sort and falls back to newest first for anything else" do
    add_car("old", updated_at: 2.days.ago)
    add_car("new")

    described_class::SORTS.each_key { |sort| expect(members(sort: sort).size).to eq(2) }
    expect(members).to eq(%w[new old])
    expect(members(sort: "id; DROP TABLE users")).to eq(%w[new old])
  end
end
