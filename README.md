# musicRight

A Clarity smart contract for tokenizing music intellectual property as royalty-bearing NFT derivatives with automated fractionalized distribution of streaming fees and licensing proceeds on the Stacks blockchain.

## Overview

musicRight enables musicians, producers, and rights holders to tokenize their music IP as NFTs with built-in fractional ownership and automated royalty distribution mechanisms. The contract manages the entire lifecycle from IP tokenization to revenue distribution, ensuring transparent and efficient royalty payments to all stakeholders.

## Features

- **Music IP Tokenization**: Mint music rights as NFTs with comprehensive metadata including title, artist, and ISRC codes
- **Fractional Ownership**: Split music rights into shares that can be independently owned and transferred
- **Automated Royalty Distribution**: Deposit streaming fees and licensing proceeds with automatic proportional distribution
- **Multi-Source Revenue Tracking**: Track royalties from different sources (streaming, licensing, synchronization, etc.)
- **On-Demand Claims**: Shareholders can claim their accumulated royalties at any time
- **Platform Fee Management**: Configurable platform fees with transparent collection and withdrawal
- **SIP-009 Compatibility**: Partial compliance with Stacks NFT standards
- **Transparent History**: Complete audit trail of all royalty distributions and share transfers

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity (Version 3)
- **Token Standard**: Custom NFT with fractional shares
- **Epoch**: Latest

### Contract Architecture

#### Data Structures

**music-ip-data**: Stores metadata for each tokenized music IP
- title: Song/album title (max 100 characters)
- artist: Artist name (max 100 characters)
- isrc: International Standard Recording Code (20 characters)
- total-shares: Total number of fractional shares
- creator: Address of the IP creator
- created-at: Block height at creation

**fractional-shares**: Tracks ownership shares per token and principal
- Composite key: token-id + owner address
- shares: Number of shares owned

**total-royalties**: Accumulated royalties per token
- amount: Total STX accumulated for distribution

**unclaimed-royalties**: Tracks claimed amounts per shareholder
- Composite key: token-id + shareholder address
- amount: Amount already claimed (used to calculate claimable balance)

**royalty-distributions**: Historical record of all deposits
- distribution-id: Sequential identifier per token
- amount: Net amount distributed (after platform fee)
- source: Revenue source identifier
- timestamp: Block height of distribution

#### Constants

- Platform fee: 2.5% (250 basis points) - configurable up to 10%
- Maximum platform fee: 10% (1000 basis points)

#### Error Codes

- u100: Owner only operation
- u101: Token not found
- u102: Unauthorized action
- u103: Already exists
- u104: Invalid amount
- u105: Insufficient balance
- u106: Invalid percentage
- u107: Transfer failed
- u108: No royalties available

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0+
- [Node.js](https://nodejs.org/) v16+ (for testing)
- [Stacks Wallet](https://www.hiro.so/wallet) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd musicRight
```

2. Navigate to the contract directory:
```bash
cd musicRight_contract
```

3. Verify contract syntax:
```bash
clarinet check
```

4. Run the test suite:
```bash
clarinet test
```

## Usage Examples

### Minting a New Music IP NFT

```clarity
;; Mint a music IP token with 10,000 fractional shares
(contract-call? .musicRight mint-music-ip
    "Song Title"
    "Artist Name"
    "USRC12345678"
    u10000)
```

### Transferring Fractional Shares

```clarity
;; Transfer 1,000 shares to another address
(contract-call? .musicRight transfer-shares
    u1                                      ;; token-id
    u1000                                   ;; shares to transfer
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)  ;; recipient
```

### Depositing Royalties

```clarity
;; Deposit 100 STX as streaming royalties
(contract-call? .musicRight deposit-royalties
    u1                    ;; token-id
    u100000000           ;; 100 STX in microSTX
    "streaming")         ;; source
```

### Claiming Royalties

```clarity
;; Claim accumulated royalties for a token
(contract-call? .musicRight claim-royalties u1)
```

### Querying Share Ownership

```clarity
;; Check how many shares an address owns
(contract-call? .musicRight get-shares
    u1                                              ;; token-id
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)   ;; owner address
```

### Checking Claimable Royalties

```clarity
;; View claimable royalties for a shareholder
(contract-call? .musicRight get-claimable-royalties
    u1                                              ;; token-id
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)   ;; shareholder address
```

## Contract Functions Documentation

### Public Functions

#### mint-music-ip
```clarity
(mint-music-ip (title (string-ascii 100)) (artist (string-ascii 100))
               (isrc (string-ascii 20)) (total-shares uint))
```
Creates a new music IP NFT with specified metadata and fractional shares. All initial shares are assigned to the creator.

**Parameters:**
- title: Name of the song or album
- artist: Artist or band name
- isrc: International Standard Recording Code
- total-shares: Total number of fractional shares to create

**Returns:** Token ID of the newly minted NFT

**Requirements:**
- total-shares must be greater than 0

---

#### transfer-shares
```clarity
(transfer-shares (token-id uint) (shares-to-transfer uint) (recipient principal))
```
Transfers fractional shares from the sender to a recipient.

**Parameters:**
- token-id: ID of the music IP token
- shares-to-transfer: Number of shares to transfer
- recipient: Address receiving the shares

**Returns:** true on success

**Requirements:**
- Sender must own sufficient shares
- shares-to-transfer must be greater than 0

---

#### deposit-royalties
```clarity
(deposit-royalties (token-id uint) (amount uint) (source (string-ascii 50)))
```
Deposits royalty payments for distribution to shareholders. Automatically deducts platform fee.

**Parameters:**
- token-id: ID of the music IP token
- amount: Total amount in microSTX
- source: Description of revenue source (e.g., "streaming", "licensing")

**Returns:** Net royalties after platform fee

**Requirements:**
- Token must exist
- Amount must be greater than 0
- Sender must have sufficient STX balance

**Fee Structure:**
- Platform fee (2.5% default) is deducted automatically
- Net royalties are added to the claimable pool

---

#### claim-royalties
```clarity
(claim-royalties (token-id uint))
```
Claims accumulated royalties proportional to the caller's share ownership.

**Parameters:**
- token-id: ID of the music IP token

**Returns:** Amount of STX claimed

**Requirements:**
- Caller must own shares in the token
- Claimable amount must be greater than 0

**Calculation:**
```
claimable = (total_royalties * shareholder_shares / total_shares) - already_claimed
```

---

#### withdraw-platform-fees
```clarity
(withdraw-platform-fees (amount uint))
```
Allows contract owner to withdraw accumulated platform fees.

**Parameters:**
- amount: Amount to withdraw in microSTX

**Returns:** Amount withdrawn

**Requirements:**
- Caller must be contract owner
- Sufficient platform fees must be available

---

#### set-platform-fee
```clarity
(set-platform-fee (new-fee uint))
```
Updates the platform fee percentage.

**Parameters:**
- new-fee: New fee in basis points (250 = 2.5%)

**Returns:** true on success

**Requirements:**
- Caller must be contract owner
- new-fee must be <= 1000 (10%)

---

### Read-Only Functions

#### get-music-ip-data
```clarity
(get-music-ip-data (token-id uint))
```
Returns complete metadata for a music IP token.

---

#### get-shares
```clarity
(get-shares (token-id uint) (owner principal))
```
Returns the number of shares owned by a specific address.

---

#### get-total-royalties
```clarity
(get-total-royalties (token-id uint))
```
Returns total accumulated royalties for a token.

---

#### get-claimable-royalties
```clarity
(get-claimable-royalties (token-id uint) (shareholder principal))
```
Calculates the amount of royalties a shareholder can currently claim.

---

#### get-distribution
```clarity
(get-distribution (token-id uint) (distribution-id uint))
```
Returns details of a specific royalty distribution event.

---

#### get-distribution-count
```clarity
(get-distribution-count (token-id uint))
```
Returns the total number of distribution events for a token.

---

#### get-last-token-id
```clarity
(get-last-token-id)
```
Returns the most recently minted token ID.

---

#### get-platform-fee-percentage
```clarity
(get-platform-fee-percentage)
```
Returns the current platform fee in basis points.

---

#### get-platform-fees-collected
```clarity
(get-platform-fees-collected)
```
Returns total platform fees available for withdrawal.

---

#### get-owner
```clarity
(get-owner (token-id uint))
```
Returns the owner of the NFT (SIP-009 compliance).

---

#### get-contract-owner
```clarity
(get-contract-owner)
```
Returns the contract owner address.

---

## Deployment Guide

### Local Development (Devnet)

1. Start a local Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract:
```clarity
(contract-call? .musicRight mint-music-ip "Test Song" "Test Artist" "TEST123" u1000)
```

### Testnet Deployment

1. Configure your Testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml`

2. Ensure thorough testing on Testnet

3. Deploy to Mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify contract on explorer:
   - [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment Configuration

After deployment, the contract owner should:

1. Verify the platform fee percentage (default 2.5%)
2. Test basic operations with small amounts
3. Document the contract address for frontend integration
4. Set up monitoring for royalty distributions

## Security Considerations

### Access Control
- The contract owner has exclusive rights to withdraw platform fees and adjust fee percentages
- Only shareholders can claim their proportional royalties
- Share transfers require sender authorization and sufficient balance

### Financial Safety
- All STX transfers use checked arithmetic to prevent overflows
- Platform fee is capped at 10% to prevent excessive fees
- Royalty calculations use integer division (rounds down)
- Claims are idempotent - calling claim-royalties multiple times only pays out newly accumulated amounts

### Best Practices

1. **Verify Metadata**: Always verify ISRC codes and metadata before minting
2. **Test Calculations**: Validate share calculations before large transfers
3. **Monitor Distributions**: Regularly check distribution history for accuracy
4. **Secure Keys**: Store private keys securely, especially for contract owner
5. **Audit Shares**: Periodically verify total shares match expected distribution
6. **Gradual Adoption**: Start with smaller royalty amounts to test the system

### Known Limitations

1. **Rounding**: Integer division in royalty calculations may result in small rounding losses
2. **NFT Custody**: The base NFT is held by the contract; fractional shares represent economic ownership
3. **No Refunds**: Deposited royalties cannot be withdrawn by the depositor
4. **Share Fragmentation**: Shares can be divided to single units, potentially complicating management
5. **On-Chain Metadata**: All metadata is stored on-chain, limiting size and flexibility

### Audit Status

This contract has not undergone a formal security audit. Users should:
- Review the code thoroughly before mainnet deployment
- Start with limited amounts during initial testing
- Consider engaging a professional auditor for production use
- Report any security concerns to the development team

## License

This project is released under the MIT License. See LICENSE file for details.

## Support and Contribution

For questions, issues, or contributions:
- Review the code in `musicRight_contract/contracts/musicRight.clar`
- Submit issues via the project repository
- Follow Clarity best practices for any modifications
- Test thoroughly on Devnet and Testnet before Mainnet deployment

## Resources

- [Clarity Language Documentation](https://docs.stacks.co/clarity/)
- [Stacks Blockchain](https://www.stacks.co/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet/)
- [SIP-009 NFT Standard](https://github.com/stacksgov/sips/blob/main/sips/sip-009/sip-009-nft-standard.md)
- [ISRC Codes](https://www.usisrc.org/)
