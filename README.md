# 🌾 Yield Farming Dashboard for Stacks

A comprehensive DeFi yield farming aggregator built on the Stacks blockchain that allows users to discover, stake, and manage their yield farming positions across multiple pools.

## 🚀 Features

- 📊 **Pool Management**: Create and manage multiple yield farming pools
- 💰 **Stake & Unstake**: Easy token staking with flexible withdrawal options  
- 🎯 **Reward Calculation**: Automatic yield calculation based on APY and time staked
- 📈 **Dashboard Analytics**: Track total value locked, user portfolios, and pool performance
- 🔧 **Admin Controls**: Pool status management and APY updates
- 💎 **Multi-Pool Support**: Stake across different pools simultaneously

## 📋 Contract Functions

### 🔧 Admin Functions
- `create-yield-pool` - Create new yield farming pools
- `update-pool-apy` - Modify pool APY rates
- `toggle-pool-status` - Enable/disable pools

### 👤 User Functions  
- `stake-tokens` - Stake tokens in yield pools
- `unstake-tokens` - Withdraw staked tokens
- `claim-rewards` - Claim accumulated rewards

### 📊 Read-Only Functions
- `get-pool-info` - Get pool details
- `get-user-stake` - Check user's stake in specific pool
- `get-pending-rewards` - Calculate pending rewards
- `get-user-dashboard` - User portfolio overview
- `get-pool-performance` - Pool analytics
- `get-total-value-locked` - Platform TVL

## 🛠️ Usage

### Creating a Pool (Admin Only)
```clarity
(contract-call? .yield-farming-dashboard create-yield-pool "STX Pool" 'SP000000000000000000002Q6VF78.stx-token u800)
```

### Staking Tokens
```clarity
(contract-call? .yield-farming-dashboard stake-tokens u1 u1000000)
```

### Claiming Rewards
```clarity
(contract-call? .yield-farming-dashboard claim-rewards u1)
```

### Checking Pool Info
```clarity
(contract-call? .yield-farming-dashboard get-pool-info u1)
```

## 📊 Data Structures

### Pool Structure
- `name`: Pool identifier
- `token-contract`: Associated token contract
- `total-staked`: Total tokens staked in pool
- `apy`: Annual percentage yield (basis points)
- `active`: Pool status
- `created-at`: Block height when created

### User Stake Structure  
- `amount`: Tokens staked by user
- `staked-at`: Block height when first staked
- `last-claim`: Last reward claim block

## 🔢 Key Metrics

- **Platform Fee**: 2.5% (250 basis points)
- **APY Range**: 0.01% - 100% (1-10000 basis points)
- **Blocks Per Year**: 52,560 (for reward calculations)

## 🎯 Error Codes

- `u100`: Unauthorized access
- `u101`: Pool not found
- `u102`: Invalid amount
- `u103`: Insufficient balance
- `u104`: Pool already exists
- `u105`: Invalid APY value
- `u106`: Pool inactive

## 🚀 Getting Started

1. Deploy the contract to Stacks testnet/mainnet
2. Create yield pools using `create-yield-pool`
3. Users can stake tokens and earn rewards
4. Monitor performance through dashboard functions

## 🔐 Security Features

- Owner-only administrative functions
- Input validation on all parameters
- Safe arithmetic operations
- Comprehensive error handling

Built with ❤️ for the Stacks DeFi ecosystem
```

**Git Commit Message:**
```
feat: implement yield farming dashboard MVP with multi-pool staking and rewards
```

**GitHub Pull Request Title:**
```
🌾 Add Yield Farming Dashboard MVP - Multi-pool DeFi aggregator for Stacks
```

**GitHub Pull Request Description:**
```
## 🌾 Yield Farming Dashboard MVP

This PR introduces a comprehensive yield farming dashboard contract for the Stacks ecosystem.

### ✨ What's Added
- **Multi-pool yield farming system** with flexible APY management
- **User staking/unstaking functionality** with automatic reward calculation  
- **Admin pool management** including creation, APY updates, and status control
- **Dashboard analytics
