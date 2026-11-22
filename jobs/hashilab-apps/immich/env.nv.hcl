
path = "nomad/jobs/immich/env"
namespace = "default"

items {
  IMMICH_SERVER_IMAGE = "3.4.0"
  IMMICH_MACHINE_LEARNING_IMAGE = "3.4.0"
  POSTGRES_IMAGE = "14-vectorchord0.4.3"
  VALKEY_IMAGE = "9.1.3"
}
