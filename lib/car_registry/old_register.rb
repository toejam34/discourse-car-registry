# frozen_string_literal: true

require "cgi"
require "strscan"

module ::CarRegistry
  # Fills in what the first import into Discourse left out, from a phpMyAdmin
  # export of the old forum's phpbb_v6register table: plaque types, the order of
  # each car's owners, hidden details and dates that came across as 1970.
  #
  # The file has private details in it, so it is only ever read from an admin's
  # upload. It is not stored, and nothing in it belongs in this repository.
  class OldRegister
    class InvalidFile < StandardError
    end

    DONE_KEY = "old_register_applied"
    INSERT = /INSERT INTO `phpbb_v6register` \(([^)]+)\) VALUES\s*/
    VALUE = /'((?:[^'\\]|\\.|'')*+)'|NULL|(-?\d+(?:\.\d+)?)/m
    ESCAPES = { "n" => "\n", "r" => "\r", "t" => "\t", "0" => "" }.freeze
    PLAQUE_TYPES = { 1 => "uk", 2 => "non_uk" }.freeze
    HIDDEN_BY_ADMIN = 1
    HIDDEN_BY_OWNER = 2

    # Tried in turn. Each leaves less to go on, in case an entry was edited.
    MATCH_ON = [
      %i[model plaque reg name notes uk],
      %i[model plaque reg name],
      %i[model plaque reg notes],
    ].freeze

    def self.applied?
      ::PluginStore.get(::CarRegistry::PLUGIN_NAME, DONE_KEY).present?
    end

    def initialize(sql)
      @old = parse(sql.dup.force_encoding("UTF-8").scrub)
      raise InvalidFile if @old.empty?

      @live =
        ::CarRegistry::CarRegistryEntry
          .includes(:car_model, :car_location)
          .select { |entry| old_models(entry).present? }
          .index_by(&:id)
      match_entries
      group_owners
    end

    def report
      {
        old_total: @old.size,
        matched: @pairs.size,
        plaque_types:
          @pairs.keys.group_by { |row| PLAQUE_TYPES[row["car_plaque_type"]] }.transform_values(
            &:size
          ),
        shared_cars: @cars.size,
        shared_entries: @cars.sum(&:size),
        hidden: hidden_entries.size,
        dates: date_fixes.size,
        joined: @joined.map { |entry| describe_live(entry) },
        missing: (@old - @pairs.keys).map { |row| describe_old(row) },
        newer: (@live.values - @pairs.values - @joined).map { |entry| describe_live(entry) },
        unclear: @unclear.flatten.map { |row| describe_old(row) },
        hidden_by_admin:
          @pairs
            .select { |row, _| row["hide_details"] == HIDDEN_BY_ADMIN }
            .map { |_, entry| describe_live(entry) },
      }
    end

    # Leaves updated_at alone so the "recently updated" order doesn't change.
    def apply!
      ::CarRegistry::CarRegistryEntry.transaction do
        @pairs.each do |row, entry|
          type = PLAQUE_TYPES[row["car_plaque_type"]]
          entry.update_columns(plaque_type: type) if type && entry.plaque_number.present?
        end

        @cars.each do |owners|
          car_id = owners.map(&:id).min
          type = owners.filter_map(&:plaque_type).first
          owners.each.with_index(1) do |entry, position|
            entry.update_columns(car_id: car_id, owner_position: position, plaque_type: type)
          end
        end

        hidden_entries.each { |entry| entry.update_columns(details_hidden: true) }

        date_fixes.each do |entry, date|
          DB.exec(
            "INSERT INTO car_registry_corrections (entry_id, field, old_value, new_value) VALUES (?, 'car_reg_date', ?, ?)",
            entry.id,
            entry.car_reg_date.iso8601,
            date.iso8601,
          )
          entry.update_columns(car_reg_date: date)
        end

        ::PluginStore.set(::CarRegistry::PLUGIN_NAME, DONE_KEY, Time.zone.now.iso8601)
      end
    end

    private

    def parse(sql)
      scanner = StringScanner.new(sql)
      rows = []

      while scanner.skip_until(INSERT)
        columns = scanner[1].scan(/\w+/)

        while scanner.skip(/\s*\(/)
          values = []
          loop do
            raise InvalidFile unless scanner.skip(/\s*/) && scanner.scan(VALUE)
            values << (scanner[1] ? unescape(scanner[1]) : scanner[2]&.to_i)
            break unless scanner.skip(/\s*,/)
          end
          raise InvalidFile if !scanner.skip(/\s*\)/) || values.size != columns.size

          rows << columns.zip(values).to_h
          break unless scanner.skip(/\s*,/)
        end
      end

      rows
    end

    def unescape(text)
      text.gsub(/\\(.)|''/m) { $1 ? ESCAPES.fetch($1, $1) : "'" }
    end

    # The old register split the 230 in two; both became "Clio V6 (230)" here.
    def old_models(entry)
      case entry.car_model&.name.to_s
      when /V6.*230/
        [1, 2]
      when /V6.*255/
        [3]
      end
    end

    # The first import changed spacing, capitals and HTML codes in places.
    def simple(text)
      CGI.unescapeHTML(CGI.unescapeHTML(text.to_s)).downcase.gsub(/[^a-z0-9]/, "")
    end

    def without_zeros(text)
      text = simple(text)
      text.delete("0").empty? ? "" : text
    end

    def old_details(row)
      {
        model: row["car_model"] == 3 ? 255 : 230,
        plaque: without_zeros(row["car_plaque"]),
        reg: without_zeros(row["car_reg_num"]),
        name: simple(row["alt_username"]),
        notes: simple(row["car_unique_info"]),
        uk: row["car_in_uk"] == 1,
      }
    end

    def live_details(entry)
      {
        model: old_models(entry) == [3] ? 255 : 230,
        plaque: without_zeros(entry.plaque_number),
        reg: without_zeros(entry.reg_number),
        name: simple(entry.username),
        notes: simple(entry.unique_information),
        uk: entry.car_location&.name == "UK",
      }
    end

    def match_entries
      @pairs = {}
      old = @old.sort_by { |row| row["car_id"] }.map { |row| [row, old_details(row)] }
      live = @live.values.sort_by(&:id).map { |entry| [entry, live_details(entry)] }

      MATCH_ON.each_with_index do |fields, round|
        old_by_key = old.group_by { |_, details| details.values_at(*fields) }
        live_by_key = live.group_by { |_, details| details.values_at(*fields) }

        old_by_key.each do |key, rows|
          entries = live_by_key[key] || []
          # Identical copies pair up in order. Anything looser must be unique.
          next if rows.size != entries.size || (round > 0 && rows.size > 1)

          rows.zip(entries) { |(row, _), (entry, _)| @pairs[row] = entry }
        end

        old.reject! { |row, _| @pairs.key?(row) }
        matched = @pairs.values.to_set
        live.reject! { |entry, _| matched.include?(entry) }
      end
    end

    # In the old register a car's owners share its model, plaque type and plaque
    # number, and plaque_order counts back from the latest owner.
    def group_owners
      @unclear = []
      @joined = []
      @cars = []
      left = @live.values - @pairs.values

      @old
        .reject { |row| row["car_plaque"].to_i.zero? }
        .group_by { |row| row.values_at("car_model", "car_plaque_type", "car_plaque") }
        .each_value do |rows|
          orders = rows.map { |row| row["plaque_order"] }
          chassis = rows.map { |row| simple(row["car_vin"]) }.reject(&:empty?).uniq
          if orders.uniq.size != orders.size || chassis.size > 1
            @unclear << rows
            next
          end

          owners = rows.sort_by { |row| row["plaque_order"] }.filter_map { |row| @pairs[row] }
          next if owners.empty?

          # Added since, with the same plaque and registration: the same car.
          known = owners.map { |entry| live_details(entry) }
          newer =
            left.select do |entry|
              details = live_details(entry)
              details[:reg].present? && details[:plaque].present? &&
                known.any? do |owner|
                  owner[:reg] == details[:reg] && owner[:model] == details[:model] &&
                    owner[:plaque].to_i == details[:plaque].to_i
                end
            end
          left -= newer
          @joined.concat(newer)

          owners = newer.sort_by { |entry| -entry.id } + owners
          @cars << owners if owners.size > 1
        end
    end

    def hidden_entries
      @hidden_entries ||=
        @pairs.select { |row, _| row["hide_details"] == HIDDEN_BY_OWNER }.values
    end

    # Old dates only had a month and a year.
    def date_fixes
      @date_fixes ||=
        @pairs.filter_map do |row, entry|
          next if entry.car_reg_date&.year != 1970
          year, month = row.values_at("car_reg_year", "car_reg_month")
          [entry, Date.new(year, month, 1)] if year.to_i > 1990 && month.to_i.between?(1, 12)
        end
    end

    def describe_old(row)
      {
        model: row["car_model"] == 3 ? "255" : "230",
        plaque: row["car_plaque"],
        plaque_type: PLAQUE_TYPES[row["car_plaque_type"]],
        name: row["alt_username"].presence,
        reg: row["car_reg_num"].presence,
        notes: CGI.unescapeHTML(row["car_unique_info"].to_s).squish.truncate(90),
      }
    end

    def describe_live(entry)
      {
        id: entry.id,
        model: old_models(entry) == [3] ? "255" : "230",
        plaque: entry.plaque_number,
        name: entry.username,
        reg: entry.reg_number.presence,
        notes: entry.unique_information.to_s.squish.truncate(90),
      }
    end
  end
end
