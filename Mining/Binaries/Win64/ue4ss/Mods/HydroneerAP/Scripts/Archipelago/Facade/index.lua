---Facade
---Exports all Facade modules
local Facade = {
    ItemReceiver = require("Archipelago.Facade.ItemReceiver"),
    --CapacityHandler = require("Archipelago.Facade.CapacityHandler"),
    ShopItemHandler = require("Archipelago.Facade.ShopItemHandler"),
    FunctionlessHandler = require("Archipelago.Facade.FunctionlessHandler"),
    RelicHandler = require("Archipelago.Facade.RelicHandler"),
    VehiculeHandler = require("Archipelago.Facade.VehiculeHandler"),
    TrapHandler = require("Archipelago.Facade.TrapHandler"),
    DeathLinkManager = require("Archipelago.Facade.DeathLinkManager"),
    LocationManager = require("Archipelago.Facade.LocationManager"),
}
return Facade
