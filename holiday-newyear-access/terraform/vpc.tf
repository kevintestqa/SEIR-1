resource "azurerm_resource_group" "new_year_rg" {
  name     = "new-year-resources"
  location = "East US"
}

resource "azurerm_network_security_group" "new_year_nsg" {
  name                = "new-year-security-group"
  location            = azurerm_resource_group.new_year_rg.location
  resource_group_name = azurerm_resource_group.new_year_rg.name

  security_rule {
    name                       = "allow-ssh"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.mac_ip_address
    destination_address_prefix = "*"
  }
}

resource "azurerm_virtual_network" "new_year_vpc" {
  name                = "new-year-vpc"
  location            = azurerm_resource_group.new_year_rg.location
  resource_group_name = azurerm_resource_group.new_year_rg.name
  address_space       = ["10.20.0.0/16"]
}

resource "azurerm_subnet" "new_year_subnet" {
  name                 = "new-year-subnet"
  resource_group_name  = azurerm_resource_group.new_year_rg.name
  virtual_network_name = azurerm_virtual_network.new_year_vpc.name
  address_prefixes     = ["10.20.1.0/24"]
}

resource "azurerm_network_interface" "new_year_nic" {
  name                = "new-year-nic"
  location            = azurerm_resource_group.new_year_rg.location
  resource_group_name = azurerm_resource_group.new_year_rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.new_year_subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.new_year_pip.id
  }
}

resource "azurerm_public_ip" "new_year_pip" {
  name                = "new-year-pip"
  location            = azurerm_resource_group.new_year_rg.location
  resource_group_name = azurerm_resource_group.new_year_rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_network_interface_security_group_association" "new_year_nic_nsg" {
  network_interface_id      = azurerm_network_interface.new_year_nic.id
  network_security_group_id = azurerm_network_security_group.new_year_nsg.id
}