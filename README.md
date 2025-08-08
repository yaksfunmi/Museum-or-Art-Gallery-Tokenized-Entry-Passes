# 🎨 Museum or Art Gallery Tokenized Entry Passes

A Clarity smart contract for NFT-based museum and art gallery entry passes with customizable expiration, resale functionality, and access tier logic.

## 🚀 Features

- **🎫 NFT-based Entry Passes**: Unique tokenized tickets for museum access
- **⏰ Customizable Expiration**: Set ticket validity periods
- **💰 Resale Marketplace**: Built-in secondary market for ticket trading
- **🏆 Access Tiers**: Basic, Premium, and VIP ticket categories
- **🏛️ Multi-Museum Support**: Support for multiple museums and galleries
- **🔐 Secure Validation**: Ticket verification and usage tracking

## 📋 Contract Overview

The contract implements the SIP-009 NFT standard and provides comprehensive ticket management for cultural institutions.

### Key Data Structures

- **Passes**: Store ticket information including museum, tier, expiration, and resale status
- **Museums**: Track registered venues with pricing and status
- **Tier Prices**: Configurable pricing for different access levels

## 🛠️ Usage Instructions

### For Museum Administrators

#### 1. Register Your Museum
```clarity
(contract-call? .Museum-or-Art-Gallery-Tokenized-Entry-Passes register-museum 
  "Metropolitan Museum" 
  u1000000  ; Basic price (1 STX)
  u2000000  ; Premium price (2 STX)
  u5000000  ; VIP price (5 STX)
)
```

#### 2. Mint Tickets for Visitors
```clarity
(contract-call? .Museum-or-Art-Gallery-Tokenized-Entry-Passes mint-pass 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ; Visitor address
  "premium"  ; Tier
  u1440      ; Duration (blocks)
)
```

#### 3. Manage Museum Status
```clarity
(contract-call? .Museum-or-Art-Gallery-Tokenized-Entry-Passes set-museum-status 
  'ST1MUSEUM-ADDRESS
  true  ; Active status
)
```

### For Ticket Holders

#### 1. List Ticket for Resale
```clarity
(contract-call? .Museum-or-Art-Gallery-Tokenized-Entry-Passes list-for-resale 
  u1         ; Token ID
  u1500000   ; Resale price
)
```

#### 2. Buy Resale Ticket
```clarity
(contract-call? .Museum-or-Art-Gallery-Tokenized-Entry-Passes buy-resale-pass u1)
```

#### 3. Use Your Ticket
```clarity
(contract-call? .Museum-or-Art-Gallery-Tokenized-Entry-Passes use-pass u1)
```

## 🔍 Read-Only Functions

### Check Ticket Validity
```clarity
(contract-call? .Museum-or-Art-Gallery-Tokenized-Entry-Passes is-pass-valid u1)
```

### Get Ticket Information
```clarity
(contract-call? .Museum-or-Art-Gallery-Tokenized-Entry-Passes get-pass-info u1)
```

### Get Museum Details
```clarity
(contract-call? .Museum-or-Art-Gallery-Tokenized-Entry-Passes get-museum-info 'ST1MUSEUM-ADDRESS)
```

## 🎯 Access Tiers

- **🎫 Basic**: Standard museum access
- **⭐ Premium**: Enhanced experience with special exhibitions
- **💎 VIP**: Exclusive access with guided tours and premium services

## 🔒 Security Features

- **Expiration Validation**: Automatic ticket expiration based on block height
- **Usage Tracking**: Single-use ticket validation
- **Owner Verification**: Secure ownership checks for all operations
- **Museum Authorization**: Only registered museums can mint tickets

## 📊 Error Codes

- `u100`: Owner only operation
- `u101`: Resource not found
- `u102`: Ticket expired
- `u103`: Ticket already used
- `u104`: Ticket not resaleable
- `u105`: Insufficient payment
- `u106`: Museum inactive
- `u107`: Invalid tier

## 🚀 Getting Started

1. Deploy the contract to Stacks blockchain
2. Register your museum using `register-museum`
3. Start minting tickets for visitors
4. Visitors can purchase, resell, and use their NFT tickets

## 📝 License

This project is open source and available under the MIT License.

---

*Built with ❤️ for the cultural community*
