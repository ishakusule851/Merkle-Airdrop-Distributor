# 🎁 Merkle Airdrop Distributor

> 🚀 A gas-efficient token airdrop system using Merkle tree verification on Stacks blockchain

## 🌟 Overview

The Merkle Airdrop Distributor is a smart contract that allows projects to distribute tokens efficiently using Merkle proofs. Instead of storing every recipient's address on-chain, this system uses a single Merkle root to verify legitimate claims, dramatically reducing gas costs and storage requirements.

## ✨ Key Features

- 🌳 **Merkle Tree Verification**: Efficient proof-based claiming system
- 🔒 **Prevent Double Claims**: Built-in protection against multiple claims per address
- ⏰ **Time-based Expiry**: Set automatic airdrop end dates
- 🛡️ **Admin Controls**: Pause, resume, and manage airdrop parameters
- 💰 **Unclaimed Token Recovery**: Withdraw unclaimed tokens after expiry
- 📊 **Multiple Claims Support**: Configure max claims per address
- 🔍 **Comprehensive Monitoring**: Track claims, balances, and status

## 🏗️ Contract Functions

### 📋 Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-airdrop-info` | 📊 Get complete airdrop status and configuration |
| `has-claimed` | ✅ Check if address has claimed tokens |
| `get-claim-status` | 🎯 Get detailed claim status for an address |
| `verify-merkle-proof` | 🔐 Verify a Merkle proof without claiming |
| `simulate-claim` | 🎮 Simulate a claim to check validity |
| `get-remaining-amount` | 💎 Get remaining unclaimed tokens |

### 🎬 Public Functions

| Function | Description |
|----------|-------------|
| `initialize-airdrop` | 🎪 Initialize the airdrop with Merkle root and settings |
| `claim-tokens` | 💰 Claim tokens with valid Merkle proof |
| `emergency-pause` | ⏸️ Pause the airdrop (admin only) |
| `emergency-resume` | ▶️ Resume the airdrop (admin only) |
| `extend-airdrop` | ⏰ Extend the airdrop end date |
| `withdraw-unclaimed-tokens` | 🏦 Withdraw unclaimed tokens after expiry |
| `update-max-claims` | 🔢 Update maximum claims per address |

## 🚀 Quick Start

### 1. 📦 Deploy the Contract

```bash
clarinet deploy
```

### 2. 🎯 Initialize Airdrop

```clarity
(contract-call? .merkle-airdrop-distributor initialize-airdrop 
    0x1234...  ;; merkle-root (buff 32)
    .my-token  ;; token-contract
    u1000000   ;; total-amount (1M tokens)
    u144000    ;; end-block (approximately 1000 blocks from now)
    u1)        ;; max-claims-per-address
```

### 3. 💎 Claim Tokens

Users can claim their tokens by providing a valid Merkle proof:

```clarity
(contract-call? .merkle-airdrop-distributor claim-tokens
    (list 0xabcd... 0xefgh... 0xijkl...)  ;; merkle-proof
    u1000)  ;; amount
```

## 🛠️ Development Setup

### Prerequisites

- 📋 [Clarinet](https://github.com/hirosystems/clarinet) installed
- 🔧 Node.js and npm/yarn
- 🦀 Rust toolchain

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd merkle-airdrop-distributor

# Install dependencies
npm install

# Run tests
clarinet test
```

## 📝 Usage Examples

### 🏗️ Creating a Merkle Tree

```javascript
// Example using merkletreejs library
const { MerkleTree } = require('merkletreejs');
const keccak256 = require('keccak256');

const recipients = [
    { address: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM', amount: 1000 },
    { address: 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG', amount: 2000 }
];

const leaves = recipients.map(item => 
    keccak256(Buffer.concat([
        Buffer.from(item.address, 'utf8'),
        Buffer.from(item.amount.toString(), 'utf8')
    ]))
);

const tree = new MerkleTree(leaves, keccak256, { sortPairs: true });
const merkleRoot = tree.getHexRoot();
```

### 🎯 Generating Proofs

```javascript
const leaf = keccak256(Buffer.concat([
    Buffer.from('ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM', 'utf8'),
    Buffer.from('1000', 'utf8')
]));

const proof = tree.getHexProof(leaf);
```

## 🔍 Error Codes

| Code | Error | Description |
|------|-------|-------------|
| `u100` | `ERR_UNAUTHORIZED` | 🚫 Only contract owner can perform this action |
| `u101` | `ERR_AIRDROP_NOT_ACTIVE` | ⏸️ Airdrop is not currently active |
| `u102` | `ERR_ALREADY_CLAIMED` | ✅ Address has reached maximum claim limit |
| `u103` | `ERR_INVALID_PROOF` | ❌ Invalid Merkle proof provided |
| `u104` | `ERR_AIRDROP_ALREADY_INITIALIZED` | 🔄 Airdrop has already been initialized |
| `u105` | `ERR_INSUFFICIENT_BALANCE` | 💸 Not enough tokens remaining in contract |
| `u106` | `ERR_TRANSFER_FAILED` | 🚨 Token transfer failed |
| `u107` | `ERR_AIRDROP_ENDED` | ⏰ Airdrop period has ended |
| `u108` | `ERR_INVALID_AMOUNT` | 📊 Invalid amount or parameter provided |

## 🔐 Security Features

- 🛡️ **Owner-only Functions**: Critical functions restricted to contract deployer
- 🚫 **Double-claim Prevention**: Track and limit claims per address
- ⏰ **Time-based Controls**: Automatic expiry and manual pause/resume
- 🔍 **Proof Verification**: Cryptographic verification of claim eligibility
- 💰 **Balance Checks**: Prevent over-distribution of tokens

## 🤝 Contributing

1. 🍴 Fork the repository
2. 🌱 Create your feature branch (`git checkout -b feature/amazing-feature`)
3. 💾 Commit your changes (`git commit -m 'Add amazing feature'`)
4. 📤 Push to the branch (`git push origin feature/amazing-feature`)
5. 🔃 Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- 🌳 Merkle Tree concept for efficient verification
- 📚 Stacks blockchain and Clarity smart contract language
- 🛠️ Clarinet development framework

---

Made with ❤️ for the Stacks community
