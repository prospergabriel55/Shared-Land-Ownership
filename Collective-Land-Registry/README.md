# Decentralized Community Land Trust Smart Contract

A blockchain-based smart contract system for managing shared ownership and governance of community land through tokenized shares.

## Overview

This smart contract implements a decentralized community land trust where members can purchase shares representing fractional ownership of land parcels. The system enables democratic governance through proposal voting and manages land usage requests in a transparent, community-driven manner.

## Features

### Core Functionality
- **Share-based Ownership**: Community members purchase shares representing fractional ownership of the entire land trust
- **Democratic Governance**: Members with minimum shares can create and vote on proposals
- **Land Management**: Registration, usage requests, and occupancy tracking for individual land parcels
- **Transparent Operations**: All transactions and governance decisions recorded on blockchain

### Key Components
- Share purchasing and transfer system
- Land parcel registration and management
- Usage request and approval workflow
- Proposal creation and voting mechanism
- Member voting power based on share ownership

## Contract Architecture

### Data Structures

#### Member Data
- `member-shares`: Maps member addresses to their share balances
- `member-voting-power`: Maps member addresses to their voting power (typically 1:1 with shares)

#### Land Management
- `land-parcels`: Stores metadata for each land parcel including location, size, type, and occupancy status
- `land-usage-requests`: Tracks requests from members to use specific land parcels

#### Governance
- `proposals`: Stores governance proposals with voting tallies and execution status
- `proposal-votes`: Prevents double-voting by tracking which members voted on which proposals

### Constants
- `MINIMUM-SHARES`: 100 shares required for governance participation
- `PROPOSAL-DURATION`: 144 blocks (approximately 24 hours) for voting period
- `TOTAL-LAND-SHARES`: 1,000,000 total shares representing complete land ownership

## Public Functions

### Share Management
- `purchase-shares(amount)`: Buy shares in the land trust
- `transfer-shares(recipient, amount)`: Transfer shares between members
- `get-member-shares(member)`: View member's share balance
- `get-member-voting-power(member)`: View member's voting power

### Land Operations
- `register-land(location, size, land-type)`: Register new land parcel (owner only)
- `request-land-usage(land-id, duration, purpose)`: Request to use specific land
- `approve-land-usage(land-id, requester)`: Approve usage request (owner only)
- `release-land(land-id)`: Release land when usage period ends
- `get-land-info(land-id)`: View land parcel details
- `is-land-available(land-id)`: Check if land is available for use

### Governance
- `create-proposal(title, description)`: Create governance proposal (requires minimum shares)
- `vote-on-proposal(proposal-id, vote-for)`: Vote on active proposal
- `get-proposal-info(proposal-id)`: View proposal details
- `has-voted(proposal-id, voter)`: Check if member has voted
- `toggle-governance()`: Enable/disable governance system (owner only)

### Information Queries
- `get-total-shares-issued()`: Total shares currently owned
- `get-available-shares()`: Shares still available for purchase
- `get-land-usage-request(land-id, requester)`: View usage request details

## Usage Workflow

### 1. Becoming a Member
```clarity
(contract-call? .land-trust purchase-shares u500)
```

### 2. Requesting Land Usage
```clarity
(contract-call? .land-trust request-land-usage u1 u1440 "Organic vegetable farming")
```

### 3. Creating Governance Proposals
```clarity
(contract-call? .land-trust create-proposal 
    "Install solar panels on community center" 
    "Proposal to install 50kW solar array to reduce energy costs and carbon footprint")
```

### 4. Voting on Proposals
```clarity
(contract-call? .land-trust vote-on-proposal u1 true)
```

## Access Control

### Member Functions
- Share purchasing and transfers
- Land usage requests
- Proposal creation (with minimum shares)
- Voting on proposals (with minimum shares)

### Owner Functions
- Land registration
- Usage request approval
- Governance system toggle
- Land release (override)

## Error Codes

- `u100`: Unauthorized access
- `u101`: Insufficient shares
- `u102`: Land not found
- `u103`: Land already exists
- `u104`: Proposal not found
- `u105`: Proposal expired
- `u106`: Already voted
- `u107`: Invalid amount
- `u108`: Transfer failed
- `u109`: Minimum shares required
- `u110`: Land occupied
- `u111`: Invalid duration

## Security Considerations

### Implemented Protections
- Minimum share requirements for governance participation
- Double-voting prevention
- Access control for administrative functions
- Input validation for all public functions
- Land occupancy status tracking

### Governance Safeguards
- Time-limited voting periods
- Share-weighted voting power
- Transparent proposal system
- Owner override capabilities for critical functions

## Deployment Requirements

### Prerequisites
- Stacks blockchain environment
- Clarity smart contract runtime
- Sufficient STX tokens for deployment

### Configuration
Before deployment, consider adjusting:
- `MINIMUM-SHARES`: Governance participation threshold
- `PROPOSAL-DURATION`: Voting period length
- `TOTAL-LAND-SHARES`: Maximum shares available

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Token Standard**: Custom share system
- **Governance Model**: Share-weighted voting
- **Land Tracking**: On-chain metadata storage