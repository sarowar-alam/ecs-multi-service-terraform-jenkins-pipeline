terraform {
  backend "s3" {
    # Backend configuration provided via -backend-config during init
    # bucket, key, and region will be passed dynamically
  }
}