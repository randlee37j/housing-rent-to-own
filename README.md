
A decentralized smart contract system that enables tenants to gradually transition from renting to owning property through automatic equity accumulation.

## Overview

This smart contract manages housing agreements where monthly rent payments automatically contribute toward property ownership. Each payment builds equity for the tenant, creating a transparent path to homeownership without requiring large upfront capital.

## Core Features

### Property Registration
- Landlords register properties with total purchase price, monthly payment amount, and duration
- Each property tracks ownership status, equity requirements, and payment schedules
- Properties can be listed, delisted, and transferred through the contract

### Rent-to-Own Agreements
- Tenants enter binding agreements with specific properties
- Monthly payments are tracked and converted to ownership equity
- Equity percentage increases automatically with each completed payment
- Agreement terms are immutable once established

### Payment Processing
- Tenants submit monthly payments through the contract
- Payments accumulate toward the total property value
- System calculates equity percentage based on payments made vs. total price
- Late payment tracking and grace period management

### Ownership Transfer
- Automatic ownership transfer when equity threshold is reached
- Verification of payment completion before transfer
- Secure transfer of property rights from landlord to tenant
- Historical record of all transactions maintained

## Technical Details

### Data Structures
- **Properties Map**: Stores property details including price, monthly amount, owner, and status
- **Agreements Map**: Tracks active rent-to-own agreements between tenants and properties
- **Payments Map**: Records all payment transactions with timestamps and amounts
- **Equity Tracking**: Real-time calculation of ownership percentage per tenant

### Security Features
- Principal-based access control
- Payment verification and validation
- State consistency checks
- Protected ownership transfers

## Usage Workflow

1. **Property Owner** registers a property with purchase terms
2. **Tenant** initiates a rent-to-own agreement for available property
3. **Monthly Payments** are submitted by tenant and recorded on-chain
4. **Equity Builds** automatically as payments accumulate
5. **Ownership Transfers** when tenant reaches required equity threshold
6. **Property Rights** are permanently transferred to tenant

## Contract Functions

The contract provides functions for:
- Property registration and management
- Agreement creation and termination
- Payment submission and verification
- Equity calculation and tracking
- Ownership transfer execution
- Data retrieval and status checks

## Configuration

Modify `Clarinet.toml` to adjust deployment settings and network configurations.

## Testing

Run contract validation:
```bash
clarinet check
```

## Development

This contract uses Clarity 2 syntax and follows best practices for secure smart contract development on the Stacks blockchain.
