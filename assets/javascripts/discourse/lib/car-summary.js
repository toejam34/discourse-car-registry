import { i18n } from "discourse-i18n";

// A plaque with its type, such as "#256 Non-UK". Blank if there isn't one.
export function plaqueSummary(car) {
  const plaque = car.plaque_number;

  if (!plaque || Number(plaque) === 0) {
    return "";
  }
  return car.plaque_type
    ? `#${plaque} ${i18n(`car_registry.plaque_types.${car.plaque_type}`)}`
    : `#${plaque}`;
}

// One line naming a car, such as "Clio V6 (255) · Iliad Blue · #206 UK".
export function carSummary(car) {
  return [
    car.model_name || i18n("car_registry.unknown_model"),
    car.colour,
    plaqueSummary(car),
  ]
    .filter(Boolean)
    .join(" · ");
}

// Dates arrive as 2024-05-31 and are shown as 31/05/2024, like the reg dates.
const shortDate = (date) => date.slice(0, 10).split("-").reverse().join("/");

export function ownedDates(car) {
  return [
    car.owned_from &&
      i18n("car_registry.owners.from", { date: shortDate(car.owned_from) }),
    car.sold_on &&
      i18n("car_registry.owners.sold", { date: shortDate(car.sold_on) }),
  ]
    .filter(Boolean)
    .join(" · ");
}
