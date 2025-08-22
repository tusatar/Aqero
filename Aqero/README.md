# Aqero Smart Contract

## Overview

The Aqero smart contract is a multi-signature governance system built on the Stacks blockchain using Clarity. It implements a consensus-based approval mechanism where multiple authorized participants (lieutenants) must approve operations before they can be executed.

**Note**: Despite the crime-themed naming convention, this is a legitimate smart contract implementing standard multi-signature functionality commonly used in DAOs and governance systems.

## Architecture

### Core Concepts

- **Kingpin**: The contract owner/administrator with special privileges
- **Lieutenants**: Authorized participants who can propose and approve operations
- **Operations**: Proposals that require multi-signature approval
- **Approval Threshold**: Minimum number of approvals needed for operation execution

### Key Features

- Multi-signature operation approval system
- Time-based operation expiration
- Activity tracking for participants
- Configurable approval thresholds
- Emergency shutdown capability

## Contract Structure

### Constants

```clarity
(define-constant kingpin tx-sender)
```

Error codes for various failure conditions:
- `err-kingpin-only` (u100): Action restricted to contract owner
- `err-not-lieutenant` (u101): Action requires lieutenant privileges
- `err-invalid-consensus` (u102): Invalid consensus parameters
- `err-already-approved` (u103): Participant already approved this operation
- `err-invalid-operation` (u104): Operation doesn't exist or invalid
- `err-insufficient-approvals` (u105): Not enough approvals to execute
- `err-operation-expired` (u106): Operation past expiration window
- `err-operation-executed` (u107): Operation already executed
- `err-lieutenant-exists` (u108): Lieutenant already exists
- `err-lieutenant-not-found` (u109): Lieutenant not found

### Configuration Variables

- `approval-threshold`: Minimum approvals needed (default: 3)
- `operation-counter`: Tracks total operations created
- `operation-window-blocks`: Time limit for operations (~24 hours at 1-minute blocks)

### Data Structures

#### Operations Map
```clarity
{
    mastermind: principal,           // Operation proposer
    job-type: (string-ascii 50),     // Operation type/description
    target-contact: (optional principal), // Target recipient (for transfers)
    payout: (optional uint),         // Amount for transfer operations
    planned-at: uint,               // Block height when created
    executed: bool,                 // Execution status
    approval-count: uint            // Current approval count
}
```

## Public Functions

### Administrative Functions (Kingpin Only)

#### `recruit-lieutenant`
Adds a new authorized participant to the system.

**Parameters:**
- `new-lieutenant` (principal): Address of the new lieutenant

**Returns:** `(response bool uint)`

**Usage:**
```clarity
(contract-call? .shadow-syndicate recruit-lieutenant 'SP1234...)
```

#### `eliminate-lieutenant`
Removes a lieutenant from the system.

**Parameters:**
- `lieutenant-to-remove` (principal): Address to remove

**Returns:** `(response bool uint)`

#### `set-approval-threshold`
Updates the minimum number of approvals required.

**Parameters:**
- `new-threshold` (uint): New approval threshold (must be > 0)

**Returns:** `(response bool uint)`

#### `initiate-shutdown`
Emergency shutdown function (implementation details not shown in contract).

**Returns:** `(response bool uint)`

### Lieutenant Functions

#### `plan-operation`
Creates a new operation proposal.

**Parameters:**
- `job-type` (string-ascii 50): Description of the operation
- `target-contact` (optional principal): Target address for transfers
- `payout` (optional uint): Amount for transfer operations

**Returns:** `(response uint uint)` - Returns the operation ID if successful

**Example:**
```clarity
(contract-call? .shadow-syndicate plan-operation 
    "transfer" 
    (some 'SP5678...) 
    (some u1000000))
```

#### `approve-operation`
Adds approval to an existing operation.

**Parameters:**
- `operation-id` (uint): ID of the operation to approve

**Returns:** `(response bool uint)`

**Validations:**
- Must be a lieutenant
- Operation must exist and not be executed
- Operation must not be expired
- Lieutenant must not have already approved

#### `execute-operation`
Executes an operation if approval threshold is met.

**Parameters:**
- `operation-id` (uint): ID of the operation to execute

**Returns:** `(response bool uint)`

**Requirements:**
- Must meet approval threshold
- Operation must not be expired or already executed

#### `process-payout`
Processes STX transfer for approved operations.

**Parameters:**
- `operation-id` (uint): ID of the transfer operation

**Returns:** `(response bool uint)`

**Special Requirements:**
- Operation must be of type "transfer"
- Must have target-contact and payout specified
- Transfers STX from contract to target

## Read-Only Functions

### `get-approval-threshold`
Returns current approval threshold.

### `is-lieutenant`
Checks if an address is an authorized lieutenant.

**Parameters:**
- `member` (principal): Address to check

### `get-lieutenant-activity`
Returns activity count for a lieutenant.

**Parameters:**
- `lieutenant` (principal): Lieutenant address

### `get-operation`
Retrieves operation details.

**Parameters:**
- `operation-id` (uint): Operation ID

### `has-approved`
Checks if a lieutenant has approved an operation.

**Parameters:**
- `operation-id` (uint): Operation ID
- `lieutenant` (principal): Lieutenant address

### `get-active-operations`
Returns the total number of operations created.

### `is-operation-expired`
Checks if an operation has expired.

**Parameters:**
- `operation-id` (uint): Operation ID

## Usage Examples

### Setting Up the System

1. **Deploy the contract** (kingpin becomes the deployer)

2. **Add lieutenants:**
```clarity
(contract-call? .shadow-syndicate recruit-lieutenant 'SP111...)
(contract-call? .shadow-syndicate recruit-lieutenant 'SP222...)
(contract-call? .shadow-syndicate recruit-lieutenant 'SP333...)
```

3. **Set approval threshold:**
```clarity
(contract-call? .shadow-syndicate set-approval-threshold u2)
```

### Creating and Executing Operations

1. **Lieutenant creates operation:**
```clarity
(contract-call? .shadow-syndicate plan-operation 
    "budget-allocation" 
    none 
    none)
```

2. **Other lieutenants approve:**
```clarity
(contract-call? .shadow-syndicate approve-operation u1)
```

3. **Execute when threshold met:**
```clarity
(contract-call? .shadow-syndicate execute-operation u1)
```

### STX Transfer Example

1. **Create transfer operation:**
```clarity
(contract-call? .shadow-syndicate plan-operation 
    "transfer" 
    (some 'SP999...) 
    (some u5000000))
```

2. **Get approvals and process payout:**
```clarity
(contract-call? .shadow-syndicate process-payout u2)
```

## Security Considerations

### Access Control
- Only the kingpin can manage lieutenants and system settings
- Only lieutenants can create, approve, and execute operations
- Double-approval prevention for the same lieutenant

### Time Limits
- Operations expire after ~24 hours (1,440 blocks)
- Expired operations cannot be approved or executed

### Consensus Mechanism
- Configurable approval threshold prevents single points of failure
- Operation creator automatically approves (counts toward threshold)

### Potential Risks
- **Kingpin centralization**: Single point of control for system administration
- **Lieutenant collusion**: Malicious lieutenants could approve harmful operations
- **Time window attacks**: Operations could be executed just before expiration

## Deployment Requirements

- Stacks blockchain testnet/mainnet
- Clarity contract deployment capability
- STX tokens for contract funding (if using transfer functionality)

## Development and Testing

### Testing Checklist
- [ ] Kingpin-only functions reject non-kingpin callers
- [ ] Lieutenant management (recruit/eliminate) works correctly
- [ ] Operation lifecycle (create → approve → execute) functions properly
- [ ] Approval threshold enforcement works
- [ ] Time-based expiration prevents stale operations
- [ ] STX transfers execute correctly for approved operations
- [ ] Activity tracking updates properly

### Common Integration Patterns
- **DAO Governance**: Use for proposal voting and execution
- **Treasury Management**: Multi-sig control over organization funds  
- **Project Milestone Approval**: Require team consensus for releases