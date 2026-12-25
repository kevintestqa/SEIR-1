output "managed_users" {
  description = "The list of managed users with their details"
  value = { for user, details in var.managed_users : user => {
    given_name = details.given_name
    surname    = details.surname
    job_title  = details.job_title
    password   = random_password.temp_password[user].result
  } }

  sensitive = true
}



