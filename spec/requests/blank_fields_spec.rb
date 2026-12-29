# frozen_string_literal: true

RSpec.describe CarRegistry::CarsController do
  fab!(:member, :user)

  let(:fields) do
    %w[
      model_id
      location_id
      colour
      trim
      plaque_number
      reg_number
      car_reg_date
      forum_name
      unique_information
    ]
  end
  let(:blanks) { fields.index_with("") }

  before do
    SiteSetting.car_registry_enabled = true
    sign_in(member)
  end

  it "lets every field be left blank on a new car" do
    post "/cars.json", params: { car: blanks }
    expect(response.status).to eq(200)

    car = CarRegistry::CarRegistryEntry.find_by(user_id: member.id)
    expect(car.attributes.slice(*fields).values).to all(be_blank)
  end

  it "lets every filled-in field be cleared" do
    car =
      CarRegistry::CarRegistryEntry.create!(
        user: member,
        username: member.username,
        car_model: CarRegistry::CarModel.create!(name: "Blank test"),
        car_location: CarRegistry::CarLocation.create!(name: "Blank test"),
        colour: "Red",
        trim: "Cup",
        plaque_number: "5",
        reg_number: "AB01 XYZ",
        car_reg_date: "2001-02-03",
        forum_name: "Toy",
        unique_information: "Notes",
      )
    expect(car.attributes.slice(*fields).values).to all(be_present)

    put "/cars/#{car.id}.json", params: { car: blanks }
    expect(response.status).to eq(200)
    expect(car.reload.attributes.slice(*fields).values).to all(be_blank)
  end
end
