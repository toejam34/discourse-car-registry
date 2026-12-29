import { i18n } from "discourse-i18n";

// One line naming a car, such as "Clio V6 (255) · Iliad Blue · #206".
export function carSummary(car) {
  const plaque = car.plaque_number;

  return [
    car.model_name || i18n("car_registry.unknown_model"),
    car.colour,
    plaque && Number(plaque) !== 0 ? `#${plaque}` : null,
  ]
    .filter(Boolean)
    .join(" · ");
}
