# CryptoVerse - Gaming Asset Inventory System

A decentralized game item management solution built on the Stacks blockchain using Clarity smart contracts.

## Overview

CryptoVerse provides a blockchain-based inventory management system for gaming assets. Players can create character inventories, manage in-game items, and collaborate with guild members through a permission-based access control system.

## Features

### Inventory Management
- Create multiple character inventories per player
- Track inventory metadata including character names and creation timestamps
- Enable or disable inventories as needed
- Transfer inventory ownership between players

### Item Operations
- Mint new items with customizable attributes and rarity levels
- Equip items and track usage history
- Modify item attributes dynamically
- Destroy items with appropriate permissions

### Guild System
- Recruit guild members with role-based permissions
- Three role levels: Spectator, Trader, and Guild Master
- Manage member access and permissions
- Remove guild members when necessary

### Permission Levels
- **Spectator (Level 1)**: Can equip items
- **Trader (Level 2)**: Can mint items and modify attributes
- **Guild Master (Level 3)**: Full control including item destruction and inventory management

## Contract Architecture

### Data Structures

**player-inventories**: Stores inventory metadata including owner, character name, creation time, status, and transaction count.

**inventory-items**: Contains item details such as hash, attributes, acquisition time, last equipped timestamp, and rarity level.

**guild-permissions**: Manages guild member roles and recruitment information.

**player-accounts**: Maps players to their list of inventory IDs.

### Error Codes

- ERR_UNAUTHORIZED (u100): Operation not authorized
- ERR_ITEM_NOT_FOUND (u101): Requested item does not exist
- ERR_ITEM_ALREADY_EXISTS (u102): Item ID already in use
- ERR_INVALID_PARAMS (u103): Invalid parameters provided
- ERR_INVENTORY_NOT_FOUND (u104): Inventory does not exist
- ERR_INSUFFICIENT_PERMISSIONS (u105): Caller lacks required permissions
- ERR_INVENTORY_DISABLED (u106): Inventory is currently disabled
- ERR_INVALID_SIGNATURE (u107): Invalid signature provided

## Public Functions

### spawn-inventory
Creates a new player inventory with a character name.

**Parameters:**
- character-name: string-ascii 64

**Returns:** Inventory ID (uint)

### mint-item
Adds a new item to an inventory.

**Parameters:**
- inventory-id: uint
- item-id: string-ascii 32
- item-hash: buff 32
- attributes: string-ascii 256
- rarity-level: uint (0-3)

**Permissions Required:** Trader role or higher

### equip-item
Marks an item as equipped and updates the last-equipped timestamp.

**Parameters:**
- inventory-id: uint
- item-id: string-ascii 32

**Permissions Required:** Spectator role or higher

### modify-item-attributes
Updates the attributes of an existing item.

**Parameters:**
- inventory-id: uint
- item-id: string-ascii 32
- new-attributes: string-ascii 256

**Permissions Required:** Trader role or higher

### destroy-item
Permanently removes an item from an inventory.

**Parameters:**
- inventory-id: uint
- item-id: string-ascii 32

**Permissions Required:** Guild Master role

### recruit-guild-member
Grants guild permissions to another player.

**Parameters:**
- inventory-id: uint
- member: principal
- role-level: uint (1-3)

**Permissions Required:** Inventory owner only

### kick-guild-member
Revokes guild permissions from a member.

**Parameters:**
- inventory-id: uint
- member: principal

**Permissions Required:** Inventory owner only

### set-inventory-status
Enables or disables an inventory.

**Parameters:**
- inventory-id: uint
- disabled: bool

**Permissions Required:** Guild Master role

### transfer-inventory
Transfers inventory ownership to another player.

**Parameters:**
- inventory-id: uint
- new-player: principal

**Permissions Required:** Inventory owner only

### toggle-server-status
Enables or disables all contract operations (contract owner only).

**Parameters:**
- offline: bool

**Permissions Required:** Contract owner only

## Read-Only Functions

### get-inventory-info
Retrieves complete inventory information.

### get-guild-permission
Returns guild permission details for a specific member.

### get-player-account
Returns all inventory IDs associated with a player.

### item-exists
Checks if an item exists in an inventory.

### get-next-inventory-id
Returns the next available inventory ID.

### is-server-offline
Returns the current server status.

## Usage Example

```clarity
;; Spawn a new inventory
(contract-call? .cryptoverse spawn-inventory "MyCharacter")

;; Mint an item (requires Trader role or inventory ownership)
(contract-call? .cryptoverse mint-item u1 "sword_001" 0x1234... "damage:100,speed:50" u2)

;; Equip an item
(contract-call? .cryptoverse equip-item u1 "sword_001")

;; Recruit a guild member
(contract-call? .cryptoverse recruit-guild-member u1 'SP2...ADDRESS u2)
```

## Security Considerations

- All operations respect the server offline status
- Permission checks are enforced at multiple levels
- Inventory owners have ultimate control over their assets
- Guild members cannot escalate their own permissions
- Transaction counts provide audit trails

## Development

This contract is written in Clarity for the Stacks blockchain. Deploy using the Stacks CLI or Clarinet development environment.
