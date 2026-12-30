export default {
  resource: "admin.adminPlugins.show",
  path: "/plugins",
  map() {
    this.route("discourse-car-registry-lists", { path: "lists" });
  },
};
