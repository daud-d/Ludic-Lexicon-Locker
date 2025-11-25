;; CryptoVerse - Gaming Asset Inventory System
;; A decentralized game item management solution built on Stacks blockchain

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ITEM_NOT_FOUND (err u101))
(define-constant ERR_ITEM_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_PARAMS (err u103))
(define-constant ERR_INVENTORY_NOT_FOUND (err u104))
(define-constant ERR_INSUFFICIENT_PERMISSIONS (err u105))
(define-constant ERR_INVENTORY_DISABLED (err u106))
(define-constant ERR_INVALID_SIGNATURE (err u107))

;; Data structures
(define-map player-inventories 
    { inventory-id: uint } 
    { 
        player: principal,
        character-name: (string-ascii 64),
        spawned-at: uint,
        is-disabled: bool,
        transaction-count: uint
    }
)

(define-map inventory-items
    { inventory-id: uint, item-id: (string-ascii 32) }
    {
        item-hash: (buff 32),
        attributes: (string-ascii 256),
        acquired-at: uint,
        last-equipped: uint,
        rarity-level: uint
    }
)

(define-map guild-permissions
    { inventory-id: uint, member: principal }
    { 
        role-level: uint,
        recruited-at: uint,
        recruited-by: principal
    }
)

(define-map player-accounts
    { player: principal }
    { inventory-ids: (list 100 uint) }
)

;; Data variables
(define-data-var next-inventory-id uint u1)
(define-data-var server-offline bool false)

;; Role levels
(define-constant ROLE_SPECTATOR u1)
(define-constant ROLE_TRADER u2)
(define-constant ROLE_GUILD_MASTER u3)

;; Private functions
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-inventory-player (inventory-id uint))
    (match (map-get? player-inventories { inventory-id: inventory-id })
        inventory-data (is-eq tx-sender (get player inventory-data))
        false
    )
)

(define-private (has-guild-permission (inventory-id uint) (member principal) (required-role uint))
    (or 
        (is-inventory-player inventory-id)
        (match (map-get? guild-permissions { inventory-id: inventory-id, member: member })
            permission-data (>= (get role-level permission-data) required-role)
            false
        )
    )
)

(define-private (is-inventory-disabled (inventory-id uint))
    (match (map-get? player-inventories { inventory-id: inventory-id })
        inventory-data (get is-disabled inventory-data)
        true
    )
)

(define-private (increment-transaction-count (inventory-id uint))
    (match (map-get? player-inventories { inventory-id: inventory-id })
        inventory-data 
        (map-set player-inventories 
            { inventory-id: inventory-id }
            (merge inventory-data { transaction-count: (+ (get transaction-count inventory-data) u1) })
        )
        false
    )
)

(define-private (add-inventory-to-account (player principal) (inventory-id uint))
    (let ((current-inventories (default-to { inventory-ids: (list) } (map-get? player-accounts { player: player }))))
        (map-set player-accounts
            { player: player }
            { inventory-ids: (unwrap-panic (as-max-len? (append (get inventory-ids current-inventories) inventory-id) u100)) }
        )
    )
)

;; Validation functions
(define-private (validate-item-hash (item-hash (buff 32)))
    (> (len item-hash) u0)
)

(define-private (validate-attributes (attributes (string-ascii 256)))
    true
)

(define-private (validate-item-id (item-id (string-ascii 32)))
    (> (len item-id) u0)
)

(define-private (validate-member (member principal))
    (not (is-eq member tx-sender))
)

;; Public functions

;; Spawn a new player inventory
(define-public (spawn-inventory (character-name (string-ascii 64)))
    (let ((inventory-id (var-get next-inventory-id)))
        (asserts! (not (var-get server-offline)) ERR_UNAUTHORIZED)
        (asserts! (> (len character-name) u0) ERR_INVALID_PARAMS)
        
        (map-set player-inventories
            { inventory-id: inventory-id }
            {
                player: tx-sender,
                character-name: character-name,
                spawned-at: block-height,
                is-disabled: false,
                transaction-count: u0
            }
        )
        
        (add-inventory-to-account tx-sender inventory-id)
        (var-set next-inventory-id (+ inventory-id u1))
        
        (ok inventory-id)
    )
)

;; Mint item to inventory
(define-public (mint-item 
    (inventory-id uint) 
    (item-id (string-ascii 32)) 
    (item-hash (buff 32))
    (attributes (string-ascii 256))
    (rarity-level uint)
)
    (begin
        (asserts! (not (var-get server-offline)) ERR_UNAUTHORIZED)
        (asserts! (has-guild-permission inventory-id tx-sender ROLE_TRADER) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-inventory-disabled inventory-id)) ERR_INVENTORY_DISABLED)
        
        (asserts! (validate-item-id item-id) ERR_INVALID_PARAMS)
        (asserts! (validate-item-hash item-hash) ERR_INVALID_PARAMS)
        (asserts! (validate-attributes attributes) ERR_INVALID_PARAMS)
        (asserts! (<= rarity-level u3) ERR_INVALID_PARAMS)
        
        (asserts! (is-none (map-get? inventory-items { inventory-id: inventory-id, item-id: item-id })) ERR_ITEM_ALREADY_EXISTS)
        
        (map-set inventory-items
            { inventory-id: inventory-id, item-id: item-id }
            {
                item-hash: item-hash,
                attributes: attributes,
                acquired-at: block-height,
                last-equipped: block-height,
                rarity-level: rarity-level
            }
        )
        
        (increment-transaction-count inventory-id)
        (ok true)
    )
)

;; Equip item from inventory
(define-public (equip-item (inventory-id uint) (item-id (string-ascii 32)))
    (begin
        (asserts! (not (var-get server-offline)) ERR_UNAUTHORIZED)
        (asserts! (has-guild-permission inventory-id tx-sender ROLE_SPECTATOR) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-inventory-disabled inventory-id)) ERR_INVENTORY_DISABLED)
        
        (asserts! (validate-item-id item-id) ERR_INVALID_PARAMS)
        
        (match (map-get? inventory-items { inventory-id: inventory-id, item-id: item-id })
            item-data
            (begin
                (map-set inventory-items
                    { inventory-id: inventory-id, item-id: item-id }
                    (merge item-data { last-equipped: block-height })
                )
                (increment-transaction-count inventory-id)
                (ok item-data)
            )
            ERR_ITEM_NOT_FOUND
        )
    )
)

;; Modify item attributes
(define-public (modify-item-attributes 
    (inventory-id uint) 
    (item-id (string-ascii 32))
    (new-attributes (string-ascii 256))
)
    (begin
        (asserts! (not (var-get server-offline)) ERR_UNAUTHORIZED)
        (asserts! (has-guild-permission inventory-id tx-sender ROLE_TRADER) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-inventory-disabled inventory-id)) ERR_INVENTORY_DISABLED)
        
        (asserts! (validate-item-id item-id) ERR_INVALID_PARAMS)
        (asserts! (validate-attributes new-attributes) ERR_INVALID_PARAMS)
        
        (match (map-get? inventory-items { inventory-id: inventory-id, item-id: item-id })
            item-data
            (begin
                (map-set inventory-items
                    { inventory-id: inventory-id, item-id: item-id }
                    (merge item-data { 
                        attributes: new-attributes,
                        last-equipped: block-height 
                    })
                )
                (ok true)
            )
            ERR_ITEM_NOT_FOUND
        )
    )
)

;; Destroy item from inventory
(define-public (destroy-item (inventory-id uint) (item-id (string-ascii 32)))
    (begin
        (asserts! (not (var-get server-offline)) ERR_UNAUTHORIZED)
        (asserts! (has-guild-permission inventory-id tx-sender ROLE_GUILD_MASTER) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-inventory-disabled inventory-id)) ERR_INVENTORY_DISABLED)
        
        (asserts! (validate-item-id item-id) ERR_INVALID_PARAMS)
        
        (asserts! (is-some (map-get? inventory-items { inventory-id: inventory-id, item-id: item-id })) ERR_ITEM_NOT_FOUND)
        
        (map-delete inventory-items { inventory-id: inventory-id, item-id: item-id })
        (ok true)
    )
)

;; Recruit guild member
(define-public (recruit-guild-member 
    (inventory-id uint) 
    (member principal) 
    (role-level uint)
)
    (begin
        (asserts! (not (var-get server-offline)) ERR_UNAUTHORIZED)
        (asserts! (is-inventory-player inventory-id) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (<= role-level ROLE_GUILD_MASTER) ERR_INVALID_PARAMS)
        (asserts! (not (is-eq member tx-sender)) ERR_INVALID_PARAMS)
        
        (map-set guild-permissions
            { inventory-id: inventory-id, member: member }
            {
                role-level: role-level,
                recruited-at: block-height,
                recruited-by: tx-sender
            }
        )
        
        (add-inventory-to-account member inventory-id)
        (ok true)
    )
)

;; Kick guild member
(define-public (kick-guild-member (inventory-id uint) (member principal))
    (begin
        (asserts! (not (var-get server-offline)) ERR_UNAUTHORIZED)
        (asserts! (is-inventory-player inventory-id) ERR_INSUFFICIENT_PERMISSIONS)
        
        (asserts! (not (is-eq member tx-sender)) ERR_INVALID_PARAMS)
        
        (map-delete guild-permissions { inventory-id: inventory-id, member: member })
        (ok true)
    )
)

;; Disable/enable inventory
(define-public (set-inventory-status (inventory-id uint) (disabled bool))
    (begin
        (asserts! (not (var-get server-offline)) ERR_UNAUTHORIZED)
        (asserts! (has-guild-permission inventory-id tx-sender ROLE_GUILD_MASTER) ERR_INSUFFICIENT_PERMISSIONS)
        
        (match (map-get? player-inventories { inventory-id: inventory-id })
            inventory-data
            (begin
                (map-set player-inventories
                    { inventory-id: inventory-id }
                    (merge inventory-data { is-disabled: disabled })
                )
                (ok true)
            )
            ERR_INVENTORY_NOT_FOUND
        )
    )
)

;; Transfer inventory ownership
(define-public (transfer-inventory (inventory-id uint) (new-player principal))
    (begin
        (asserts! (not (var-get server-offline)) ERR_UNAUTHORIZED)
        (asserts! (is-inventory-player inventory-id) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-eq new-player tx-sender)) ERR_INVALID_PARAMS)
        
        (match (map-get? player-inventories { inventory-id: inventory-id })
            inventory-data
            (begin
                (map-set player-inventories
                    { inventory-id: inventory-id }
                    (merge inventory-data { player: new-player })
                )
                (add-inventory-to-account new-player inventory-id)
                (ok true)
            )
            ERR_INVENTORY_NOT_FOUND
        )
    )
)

;; Server maintenance (contract owner only)
(define-public (toggle-server-status (offline bool))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (var-set server-offline offline)
        (ok true)
    )
)

;; Read-only functions

(define-read-only (get-inventory-info (inventory-id uint))
    (map-get? player-inventories { inventory-id: inventory-id })
)

(define-read-only (get-guild-permission (inventory-id uint) (member principal))
    (map-get? guild-permissions { inventory-id: inventory-id, member: member })
)

(define-read-only (get-player-account (player principal))
    (map-get? player-accounts { player: player })
)

(define-read-only (item-exists (inventory-id uint) (item-id (string-ascii 32)))
    (is-some (map-get? inventory-items { inventory-id: inventory-id, item-id: item-id }))
)

(define-read-only (get-next-inventory-id)
    (var-get next-inventory-id)
)

(define-read-only (is-server-offline)
    (var-get server-offline)
)