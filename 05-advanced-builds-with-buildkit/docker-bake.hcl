group "default" {
  targets = ["api", "web"]
}

target "api" {
  context = "api"
  tags    = ["m05-api:bake"]
}

target "web" {
  context = "web"
  tags    = ["m05-web:bake"]
}
