resource "azurerm_linux_virtual_machine" "new_year_vm" {
  name                = "new-year-vm"
  location            = azurerm_resource_group.new_year_rg.location
  resource_group_name = azurerm_resource_group.new_year_rg.name
  size                = "Standard_D2as_v4"
  admin_username      = "azureuser"

  network_interface_ids = [
    azurerm_network_interface.new_year_nic.id
  ]

  admin_ssh_key {
    username   = "azureuser"
    public_key = tls_private_key.new_year_vm_key.public_key_openssh
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_virtual_machine_extension" "new_year_vm_ext" {
  name                 = "new-year-vm-ext"
  virtual_machine_id   = azurerm_linux_virtual_machine.new_year_vm.id
  publisher            = "Microsoft.Azure.ActiveDirectory"
  type                 = "AADSSHLoginForLinux"
  type_handler_version = "1.0"
  auto_upgrade_minor_version = true

}

resource "azurerm_role_assignment" "new_year_vm_role" {
  scope                = azurerm_linux_virtual_machine.new_year_vm.id
  role_definition_name = "Virtual Machine User Login"
  principal_id         = azuread_user.new_year_user["newyear"].object_id
}

resource "tls_private_key" "new_year_vm_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}
