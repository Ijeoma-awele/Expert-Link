# Expert Link Smart Contract

A decentralized platform built on Stacks blockchain for connecting clients with verified experts and handling outcome-based payments through milestone systems.

## Overview

Expert Link solves the trust problem in freelance and consulting relationships by providing:
- **Expert verification system** with multiple trust levels
- **Escrow-based payments** that protect both parties
- **Milestone-driven project management** ensuring deliverable-based compensation
- **Transparent rating system** for building reputation
- **Automated payment distribution** with platform fee handling

## Features

### 🔐 Expert Verification System
- Multi-level verification (None, Basic, Verified, Premium)
- Contract owner can verify expert credentials
- Public verification status for transparency
- Rating system based on completed projects

### 💰 Secure Escrow Payments
- All project payments held in smart contract escrow
- Funds only released upon milestone completion and client approval
- Automatic platform fee deduction
- Refund mechanism for cancelled projects

### 📋 Milestone-Based Project Management
- Projects divided into trackable milestones
- Each milestone has specific payment percentage
- Expert completes, client approves workflow
- Progressive payment release system

### 📊 Project State Management
- **Open**: Project created, awaiting expert acceptance
- **In Progress**: Expert accepted, milestones being worked on
- **Completed**: All milestones finished and approved
- **Disputed**: Conflict resolution needed
- **Cancelled**: Project terminated with escrow refund

## Contract Architecture

### Data Structures

#### Experts
```clarity
{
  wallet: principal,
  name: (string-ascii 50),
  expertise-area: (string-ascii 100),
  verification-level: uint,
  rating: uint,
  total-projects: uint,
  created-at: uint
}
```

#### Projects
```clarity
{
  client: principal,
  expert-id: uint,
  title: (string-ascii 100),
  description: (string-ascii 500),
  payment-amount: uint,
  milestone-count: uint,
  completed-milestones: uint,
  state: uint,
  created-at: uint,
  deadline: uint
}
```

#### Milestones
```clarity
{
  description: (string-ascii 200),
  payment-percentage: uint,
  completed: bool,
  approved-by-client: bool
}
```

## Core Functions

### Expert Management

#### `register-expert`
Register as an expert on the platform.
```clarity
(register-expert (name (string-ascii 50)) (expertise-area (string-ascii 100)))
```
- **Parameters**: Expert name and area of expertise
- **Returns**: Expert ID
- **Access**: Any user (once per wallet)

#### `verify-expert`
Verify an expert's credentials (owner only).
```clarity
(verify-expert (expert-id uint) (verification-level uint))
```
- **Parameters**: Expert ID and verification level (0-3)
- **Returns**: Success boolean
- **Access**: Contract owner only

### Project Lifecycle

#### `create-project`
Create a new project with escrow payment.
```clarity
(create-project (expert-id uint) (title (string-ascii 100)) (description (string-ascii 500)) (payment-amount uint) (deadline uint))
```
- **Parameters**: Expert ID, project details, payment amount, deadline
- **Returns**: Project ID
- **Access**: Any user
- **Payment**: STX transferred to escrow

#### `add-milestone`
Add milestones to a project.
```clarity
(add-milestone (project-id uint) (description (string-ascii 200)) (payment-percentage uint))
```
- **Parameters**: Project ID, milestone description, payment percentage (basis points)
- **Returns**: Milestone ID
- **Access**: Project client only

#### `start-project`
Expert accepts and starts the project.
```clarity
(start-project (project-id uint))
```
- **Parameters**: Project ID
- **Returns**: Success boolean
- **Access**: Assigned expert only

#### `complete-milestone`
Expert marks milestone as completed.
```clarity
(complete-milestone (project-id uint) (milestone-id uint))
```
- **Parameters**: Project ID, Milestone ID
- **Returns**: Success boolean
- **Access**: Assigned expert only

#### `approve-milestone`
Client approves milestone and releases payment.
```clarity
(approve-milestone (project-id uint) (milestone-id uint))
```
- **Parameters**: Project ID, Milestone ID
- **Returns**: Success boolean
- **Access**: Project client only
- **Effect**: Releases milestone payment to expert, platform fee to owner

#### `complete-project`
Mark entire project as finished.
```clarity
(complete-project (project-id uint))
```
- **Parameters**: Project ID
- **Returns**: Success boolean
- **Access**: Project client only

#### `cancel-project`
Cancel project and refund remaining escrow.
```clarity
(cancel-project (project-id uint))
```
- **Parameters**: Project ID
- **Returns**: Success boolean
- **Access**: Project client only
- **Effect**: Refunds remaining escrow to client

### Read-Only Functions

#### `get-expert`
Retrieve expert information by ID.
```clarity
(get-expert (expert-id uint))
```

#### `get-expert-by-wallet`
Retrieve expert information by wallet address.
```clarity
(get-expert-by-wallet (wallet principal))
```

#### `get-project`
Retrieve project information.
```clarity
(get-project (project-id uint))
```

#### `get-milestone`
Retrieve milestone information.
```clarity
(get-milestone (project-id uint) (milestone-id uint))
```

#### `get-escrow-amount`
Get remaining escrow amount for a project.
```clarity
(get-escrow-amount (project-id uint))
```

## Usage Workflow

### For Experts

1. **Register**: Call `register-expert` with your details
2. **Get Verified**: Contact platform owner for verification
3. **Accept Projects**: Use `start-project` when clients create projects for you
4. **Complete Work**: Mark milestones complete with `complete-milestone`
5. **Receive Payment**: Automatic when client approves milestones

### For Clients

1. **Find Expert**: Query expert information using read functions
2. **Create Project**: Call `create-project` with payment in escrow
3. **Add Milestones**: Structure project using `add-milestone`
4. **Monitor Progress**: Expert will complete milestones
5. **Approve & Pay**: Use `approve-milestone` to release payments
6. **Complete**: Call `complete-project` when satisfied

## Security Features

### Access Control
- Role-based permissions (client, expert, owner)
- Wallet-based authentication
- State validation for all operations

### Payment Security
- Escrow system protects both parties
- Milestone-based release prevents payment disputes
- Platform fee automatically handled
- Refund mechanism for cancellations

### Data Integrity
- Immutable project history
- Transparent milestone tracking
- Public verification status
- Comprehensive error handling

## Error Codes

- `u100`: Owner only operation
- `u101`: Resource not found
- `u102`: Unauthorized access
- `u103`: Invalid state for operation
- `u104`: Insufficient payment
- `u105`: Resource already exists
- `u106`: Invalid parameter value

## Platform Economics

### Fee Structure
- Default platform fee: 5% (500 basis points)
- Maximum fee: 20% (2000 basis points)
- Fee adjustable by contract owner
- Deducted from each milestone payment

### Payment Flow
1. Client deposits full project amount to escrow
2. Milestone completion triggers payment calculation
3. Platform fee deducted from milestone payment
4. Remaining amount sent to expert
5. Escrow balance reduced accordingly

## Development & Testing

### Prerequisites
- [Clarinet CLI](https://github.com/hirosystems/clarinet)
- Node.js for testing

### Setup
```bash
# Clone the project
git clone <repository-url>
cd expert-link

# Check contract syntax
clarinet check

# Run tests
npm install
npm test
```

### Deployment
```bash
# Deploy to testnet
clarinet publish --testnet

# Deploy to mainnet
clarinet publish --mainnet
```

## Contract Constants

### Verification Levels
- `verification-none`: 0 (Default)
- `verification-basic`: 1
- `verification-verified`: 2
- `verification-premium`: 3

### Project States
- `project-open`: 0 (Created, awaiting expert)
- `project-in-progress`: 1 (Expert accepted)
- `project-completed`: 2 (All milestones done)
- `project-disputed`: 3 (Conflict resolution)
- `project-cancelled`: 4 (Terminated)

## Future Enhancements

### Planned Features
- Dispute resolution system with arbitrators
- Multi-expert project support
- Reputation-based matching algorithm
- Integration with external verification services
- Mobile SDK for easier integration

### Governance
- Transition to DAO governance model
- Community-driven fee adjustment
- Expert verification committee
- Dispute resolution voting

## Contributing

We welcome contributions! Please read our contributing guidelines and submit pull requests for any improvements.

### Development Guidelines
- Follow Clarity best practices
- Include comprehensive tests
- Update documentation
- Maintain backward compatibility

## License

This project is licensed under the MIT License - see the LICENSE file for details.
