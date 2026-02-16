# AlertDAO

Rapid response governance contract enabling swift decision-making during critical events through time-weighted voting and expedited execution for disaster coordination.

## Overview

AlertDAO is a specialized governance smart contract built on the Stacks blockchain using Clarity. It is designed to facilitate rapid decision-making during critical events by implementing a severity-based voting system with time-weighted votes. The contract enables organizations to respond quickly to emergencies while maintaining democratic governance principles.

## Features

### Time-Weighted Voting
- Votes cast earlier in the voting period carry more weight than later votes
- Early votes (first 1/3 of period): 2x weight
- Mid-period votes (middle 1/3): 1.5x weight
- Late votes (final 1/3): 1x weight
- Encourages prompt participation and reduces last-minute manipulation

### Severity-Based Voting Periods
The contract implements four severity levels, each with different voting durations:
- **Low Severity**: 1440 blocks (~10 days)
- **Medium Severity**: 720 blocks (~5 days)
- **High Severity**: 144 blocks (~1 day)
- **Critical Severity**: 14 blocks (~2 hours)

### Emergency Execution
- Critical proposals can be executed immediately once passing threshold is met
- Standard proposals require waiting until voting period expires
- Prevents delays in urgent disaster response scenarios

### Member-Based Governance
- Weighted voting power based on member registration
- Active/inactive member status management
- Owner-controlled member registration and updates

### Configurable Parameters
- Adjustable quorum requirements (minimum total voting weight)
- Configurable pass threshold (percentage needed to pass)
- Default: 60% approval with 100 minimum voting weight

## Technical Specifications

### Blockchain Platform
- **Platform**: Stacks Blockchain
- **Language**: Clarity
- **Clarity Version**: 3
- **Epoch**: Latest

### Contract Architecture

#### Data Structures

**Members Map**
```clarity
{
  voting-power: uint,
  joined-at: uint,
  is-active: bool
}
```

**Proposals Map**
```clarity
{
  proposer: principal,
  title: (string-ascii 100),
  description: (string-utf8 500),
  severity: uint,
  created-at: uint,
  expires-at: uint,
  yes-votes: uint,
  no-votes: uint,
  executed: bool,
  execution-data: (optional (string-utf8 500))
}
```

**Votes Map**
```clarity
{
  vote: bool,
  weight: uint,
  voted-at: uint
}
```

#### Error Codes
- `u100`: Owner-only action
- `u101`: Not authorized
- `u102`: Proposal not found
- `u103`: Proposal expired
- `u104`: Proposal not passed
- `u105`: Already voted
- `u106`: Proposal already executed
- `u107`: Invalid severity
- `u108`: Not a member
- `u109`: Proposal still active

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (for testing)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd AlertDAO
```

2. Navigate to the contract directory:
```bash
cd AlertDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run Clarinet check:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Initialize the Contract

```clarity
;; Initialize the contract (owner only, called once)
(contract-call? .AlertDAO initialize)
```

### Register Members

```clarity
;; Register a new member with voting power
(contract-call? .AlertDAO register-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u50)

;; Update existing member
(contract-call? .AlertDAO update-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u75 true)
```

### Create a Proposal

```clarity
;; Create a critical severity proposal
(contract-call? .AlertDAO create-proposal
  "Emergency Response Activation"
  "Activate emergency response protocol for natural disaster coordination"
  u4) ;; severity-critical

;; Create a low severity proposal
(contract-call? .AlertDAO create-proposal
  "Update Documentation"
  "Approve updated governance documentation"
  u1) ;; severity-low
```

### Vote on Proposals

```clarity
;; Cast a yes vote on proposal #1
(contract-call? .AlertDAO cast-vote u1 true)

;; Cast a no vote on proposal #2
(contract-call? .AlertDAO cast-vote u2 false)
```

### Execute Proposals

```clarity
;; Standard execution (after voting period expires)
(contract-call? .AlertDAO execute-proposal u1 "Response protocol activated successfully")

;; Emergency execution (for critical proposals that have passed)
(contract-call? .AlertDAO emergency-execute u2 "Immediate action taken")
```

### Query Contract State

```clarity
;; Get proposal details
(contract-call? .AlertDAO get-proposal u1)

;; Check proposal status
(contract-call? .AlertDAO get-proposal-status u1)

;; Get member information
(contract-call? .AlertDAO get-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Check if proposal passed
(contract-call? .AlertDAO has-passed u1)

;; Get governance parameters
(contract-call? .AlertDAO get-governance-params)
```

## Contract Functions Documentation

### Public Functions

#### `initialize`
Initializes the contract and registers the owner as the first member.
- **Access**: Owner only
- **Returns**: `(ok true)` on success
- **Error**: `err-owner-only`, `err-not-authorized`

#### `register-member (member principal) (voting-power uint)`
Registers a new DAO member with specified voting power.
- **Access**: Owner only
- **Parameters**:
  - `member`: Principal address of the new member
  - `voting-power`: Voting weight assigned to the member
- **Returns**: `(ok true)` on success
- **Error**: `err-owner-only`

#### `update-member (member principal) (voting-power uint) (is-active bool)`
Updates an existing member's voting power and active status.
- **Access**: Owner only
- **Parameters**:
  - `member`: Principal address to update
  - `voting-power`: New voting weight
  - `is-active`: Active status flag
- **Returns**: `(ok true)` on success
- **Error**: `err-owner-only`

#### `create-proposal (title string-ascii) (description string-utf8) (severity uint)`
Creates a new proposal with specified severity level.
- **Access**: Active members only
- **Parameters**:
  - `title`: Proposal title (max 100 ASCII chars)
  - `description`: Detailed description (max 500 UTF-8 chars)
  - `severity`: Severity level (1-4)
- **Returns**: `(ok proposal-id)` on success
- **Errors**: `err-not-member`, `err-not-authorized`, `err-invalid-severity`

#### `cast-vote (proposal-id uint) (vote-yes bool)`
Casts a time-weighted vote on an active proposal.
- **Access**: Active members only
- **Parameters**:
  - `proposal-id`: ID of the proposal
  - `vote-yes`: true for yes, false for no
- **Returns**: `(ok final-weight)` - the calculated vote weight
- **Errors**: `err-not-member`, `err-proposal-not-found`, `err-already-voted`, `err-proposal-expired`, `err-not-authorized`

#### `execute-proposal (proposal-id uint) (execution-data string-utf8)`
Executes a passed proposal after its voting period has ended.
- **Access**: Active members only
- **Parameters**:
  - `proposal-id`: ID of the proposal
  - `execution-data`: Execution notes (max 500 UTF-8 chars)
- **Returns**: `(ok true)` on success
- **Errors**: `err-not-member`, `err-proposal-not-found`, `err-proposal-already-executed`, `err-proposal-active`, `err-proposal-not-passed`, `err-not-authorized`

#### `emergency-execute (proposal-id uint) (execution-data string-utf8)`
Executes a critical severity proposal before voting period ends if passed.
- **Access**: Active members only, critical proposals only
- **Parameters**:
  - `proposal-id`: ID of the critical proposal
  - `execution-data`: Execution notes (max 500 UTF-8 chars)
- **Returns**: `(ok true)` on success
- **Errors**: `err-not-member`, `err-proposal-not-found`, `err-not-authorized`, `err-proposal-already-executed`, `err-proposal-expired`, `err-proposal-not-passed`

#### `update-quorum (new-quorum uint)`
Updates the minimum quorum requirement.
- **Access**: Owner only
- **Parameters**:
  - `new-quorum`: New minimum total voting weight required
- **Returns**: `(ok true)` on success
- **Error**: `err-owner-only`

#### `update-threshold (new-threshold uint)`
Updates the pass threshold percentage.
- **Access**: Owner only
- **Parameters**:
  - `new-threshold`: New percentage threshold (0-100)
- **Returns**: `(ok true)` on success
- **Errors**: `err-owner-only`, `err-not-authorized`

### Read-Only Functions

#### `get-voting-period (severity uint)`
Returns the voting period in blocks for a given severity level.
- **Parameters**: `severity` - Severity level (1-4)
- **Returns**: Number of blocks for voting period

#### `calculate-time-weight (proposal-id uint)`
Calculates the current time-based voting weight multiplier for a proposal.
- **Parameters**: `proposal-id` - Proposal identifier
- **Returns**: Weight multiplier (100, 150, or 200)

#### `has-passed (proposal-id uint)`
Checks if a proposal has met quorum and threshold requirements.
- **Parameters**: `proposal-id` - Proposal identifier
- **Returns**: `true` if passed, `false` otherwise

#### `get-proposal (proposal-id uint)`
Retrieves complete proposal details.
- **Parameters**: `proposal-id` - Proposal identifier
- **Returns**: `(ok (some proposal-data))` or `(ok none)`

#### `get-vote (proposal-id uint) (voter principal)`
Retrieves vote details for a specific voter on a proposal.
- **Parameters**:
  - `proposal-id` - Proposal identifier
  - `voter` - Voter principal address
- **Returns**: `(ok (some vote-data))` or `(ok none)`

#### `get-member (member principal)`
Retrieves member details.
- **Parameters**: `member` - Member principal address
- **Returns**: `(ok (some member-data))` or `(ok none)`

#### `get-proposal-count`
Returns the total number of proposals created.
- **Returns**: `(ok count)`

#### `get-governance-params`
Returns current governance parameters.
- **Returns**: `(ok {minimum-quorum: uint, pass-threshold: uint})`

#### `get-proposal-status (proposal-id uint)`
Returns comprehensive status information for a proposal.
- **Parameters**: `proposal-id` - Proposal identifier
- **Returns**: `(ok {is-active: bool, is-passed: bool, is-executed: bool, time-weight: uint})`

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and test interactively:
```clarity
(contract-call? .AlertDAO initialize)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply -p AlertDAO_contract -n testnet
```

3. Verify deployment using Stacks Explorer

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml`

2. Ensure comprehensive testing is complete

3. Deploy to mainnet:
```bash
clarinet deployments apply -p AlertDAO_contract -n mainnet
```

4. Initialize the contract:
```clarity
(contract-call? '<deployer>.<contract-name> initialize)
```

5. Register initial members and configure governance parameters

## Security Considerations

### Access Control
- Owner-only functions are protected by `contract-owner` validation
- Member actions require active membership status
- Vote manipulation prevented by single-vote-per-member constraint

### Time-Based Security
- Proposals have expiration times based on severity
- Time-weighted voting prevents last-minute vote rushing
- Emergency execution limited to critical severity proposals

### Vote Integrity
- Votes are immutable once cast
- Double voting prevented through vote tracking map
- Proposal execution prevented if not passed or already executed

### Best Practices
1. Carefully vet all registered members
2. Regularly review and update governance parameters
3. Monitor proposal execution and member activity
4. Use multi-signature wallets for owner operations
5. Conduct thorough testing before mainnet deployment
6. Keep voting power distribution balanced to prevent centralization
7. Document all emergency executions with detailed execution-data

### Known Limitations
- Contract owner has significant control (member management, parameter updates)
- No built-in mechanism for owner transfer
- Voting power changes do not affect ongoing proposals
- Execution data is stored but not enforced on-chain
- No built-in dispute resolution mechanism

## Testing

Run the test suite:
```bash
clarinet test
```

Generate coverage report:
```bash
clarinet test --coverage
```

## Contributing

Contributions are welcome. Please:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with detailed description

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Support

For questions, issues, or feature requests, please open an issue on the project repository.

## Version History

### Version 1.0.0
- Initial release
- Time-weighted voting implementation
- Severity-based voting periods
- Emergency execution for critical proposals
- Member management system
- Configurable governance parameters
