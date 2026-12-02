---@alias inventory string | number | OxInventory | table

---@class OxInventory
---@field id string | number
---@field label string | number
---@field type string
---@field slots number
---@field weight number
---@field maxWeight number
---@field owner? string | number | boolean
---@field items table
---@field changed? boolean
---@field coords? vector3
---@field distance? number
---@field instance? number | string
---@field dbId? string | number
---@field player? table
---@field time number
---@field usingItem? boolean
---@field weapon? number
---@class OxItem
---@field close? boolean
---@field consume? number
---@field stack? boolean
---@field weight? number

---@class OxClientItem: OxItem
---@field count? number
---@field effect? function
---@field export? string | function
---@field server? table
---@field slot? number

---@class OxServerItem: OxItem
---@field cb? function
---@field client? table
---@field durability? boolean | number

---@class OxWeapon: OxItem
---@field client? table
---@field count? number
---@field durability? boolean | number
---@field hash? number
---@field model? number | string
---@field server? table
---@field stack? boolean
---@field weapon? boolean

---@class SlotWithItem
---@field component? boolean
---@field consume? number
---@field count number
---@field metadata table
---@field server? table
---@field slot number
---@field weight number

---@class TemporaryStashProperties
---@field name? string