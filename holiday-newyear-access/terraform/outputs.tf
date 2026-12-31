output "new_year_users" {
  description = "The list of managed users with their details"
  value = { for user, details in var.new_year_user : user => {
    given_name = details.given_name
    surname    = details.surname
    job_title  = details.job_title
    password   = random_password.temp_password[user].result
  } }

  sensitive = true
}