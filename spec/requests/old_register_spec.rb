# frozen_string_literal: true

RSpec.describe CarRegistry::OldRegisterController do
  fab!(:admin)
  fab!(:member, :user)

  let(:clio) { CarRegistry::CarModel.create!(name: "Clio V6 (255)") }
  let(:columns) do
    %w[
      car_id
      alt_username
      hide_details
      plaque_order
      car_in_uk
      car_model
      car_plaque
      car_plaque_type
      car_unique_info
      car_reg_month
      car_reg_year
      car_vin
      car_reg_num
    ]
  end

  # Made-up cars, in the shape phpMyAdmin exports them.
  let(:sql) { <<~SQL }
    INSERT INTO `phpbb_v6register` (#{columns.map { |name| "`#{name}`" }.join(", ")}) VALUES
    (1, 'Older', 0, 2, 0, 3, 256, 1, 'It\\'s (nice), &quot;honest&quot;\\nreally; ok', 5, 2004, 'VIN1', 'AB01 CDE'),
    (2, 'Newer', 2, 1, 0, 3, 256, 1, '', 0, 0, 'VIN1', ''),
    (3, 'Abroad', 0, 1, 0, 3, 256, 2, '', 0, 0, '', '');
    INSERT INTO `phpbb_v6register` (#{columns.map { |name| "`#{name}`" }.join(", ")}) VALUES
    (4, '', 0, 1, 0, 3, 300, 1, 'Never came across', 0, 0, '', '');
  SQL

  before do
    SiteSetting.car_registry_enabled = true
    @older =
      add_car("Older", unique_information: "It's (nice), \"honest\"\nreally; ok", reg_number: "AB01 CDE", car_reg_date: "1970-08-20")
    @newer = add_car("newer")
    @abroad = add_car("Abroad")
    @added_since = add_car("Buyer", reg_number: "AB01CDE")
  end

  def add_car(username, **attrs)
    CarRegistry::CarRegistryEntry.create!(
      username: username,
      model_id: clio.id,
      plaque_number: "256",
      updated_at: 1.year.ago,
      **attrs,
    )
  end

  def upload(contents, **params)
    file = Tempfile.new
    file.write(contents)
    file.rewind
    post "/cars/old-register.json", params: { file: Rack::Test::UploadedFile.new(file), **params }
  end

  it "is for admins only" do
    sign_in(member)
    upload(sql, apply: true)
    expect(response.status).to eq(403)
  end

  it "reports without changing anything, then applies once" do
    sign_in(admin)
    before = CarRegistry::CarRegistryEntry.order(:id).map(&:attributes)

    upload(sql, apply: false)
    report = response.parsed_body["report"]
    expect(report).to include("matched" => 3, "hidden" => 1, "dates" => 1, "shared_cars" => 1)
    expect(report["missing"].map { |car| car["plaque"] }).to eq([300])
    expect(report["joined"].map { |car| car["name"] }).to eq(["Buyer"])
    expect(CarRegistry::CarRegistryEntry.order(:id).map(&:attributes)).to eq(before)

    upload(sql, apply: true)
    expect(response.status).to eq(200)

    owners = CarRegistry::CarRegistryEntry.where(car_id: @older.id).order(:owner_position)
    expect(owners.map(&:username)).to eq(%w[Buyer newer Older])
    expect(owners.map(&:plaque_type).uniq).to eq(["uk"])
    expect(owners.map(&:details_hidden)).to eq([false, true, false])
    expect(@older.reload.car_reg_date.to_date).to eq(Date.new(2004, 5, 1))
    expect(@older.updated_at).to be < 1.month.ago
    expect(@abroad.reload).to have_attributes(car_id: nil, plaque_type: "non_uk")

    upload(sql, apply: true)
    expect(response.status).to eq(422)
  end

  it "refuses any other file" do
    sign_in(admin)
    upload("hello")
    expect(response.status).to eq(422)
  end
end
