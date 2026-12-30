# TurboRenault Discourse Car Registry

Native vehicle registry for TurboRenault's Discourse forum.

## What it provides

- Public car directory at `/cars`
- Search by username, registration, plaque/build number, project name and notes
- Filter by model and location
- Sort by any column heading; click again to reverse it. Blank values always come last
- Entries show as cards with a sort menu on phones and other narrow screens
- Registered members can add vehicles when `car_registry_allow_all_users_to_add` is enabled
- Owners and administrators can edit/remove entries
- Administrators can add a car for any member, and change which member a car belongs to
- Members can claim an entry with no owner ("This is my car"); admins approve or reject claims at `/review`
- Plaques are marked UK or non-UK, because each had its own numbers
- Each car is listed once, under its latest owner, with everyone who has had it in a history timeline
- Adding a car with a plaque that's already listed asks whether you're its new owner
- Owners can add when they bought and sold the car, and can hide their details from other members
- Admins can fill in plaque types, owner order and hidden details from an export of the old register. The file is private: it's read once, never stored, and must not be added to this repository
- Members' cars are listed on their forum profile
- Administrators can add, rename, reorder and retire the models, colours and locations on offer, under Admin > Plugins > Car Registry > Lists. One that cars use can't be deleted, only retired
- Light/dark theme-friendly styling

## Install from GitHub

Add the plugin to the Discourse container's `turborenault.yml` under `hooks.after_code`, or install it through the Discourse plugin configuration used by your deployment:

```yaml
hooks:
  after_code:
    - exec:
        cd: $home/plugins
        cmd:
          - git clone https://github.com/toejam34/discourse-car-registry.git
```

Rebuild the app container:

```bash
./launcher rebuild turborenault
```

`turborenault` is the name of TurboRenault's Discourse container.

## API smoke tests

After rebuilding:

```text
https://turborenault.co.uk/cars.json
https://turborenault.co.uk/cars/meta.json
https://turborenault.co.uk/cars
```

`/cars` is the Ember frontend route; `/cars.json` and `/cars/meta.json` are the JSON endpoints.
