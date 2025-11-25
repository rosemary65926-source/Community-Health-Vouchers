# Community Health Vouchers

A blockchain-based system for subsidizing clinic visits and vaccinations for low-income patients through transparent, verifiable health vouchers.

## Overview

Community Health Vouchers provides a decentralized solution for managing healthcare subsidies. The system enables funding organizations to deposit funds into a voucher pool, which can then be redeemed by verified clinics when they provide services to eligible patients. All transactions are recorded on-chain, ensuring transparency and accountability.

## Problem Statement

Low-income communities often struggle to access basic healthcare services due to financial barriers. Traditional subsidy programs face challenges including:

- Lack of transparency in fund allocation
- Difficulty verifying service delivery
- Administrative overhead and delays
- Limited accountability for fund usage

## Solution

This smart contract system addresses these challenges by:

1. **Transparent Fund Management**: All deposits and redemptions are recorded on-chain
2. **Verified Service Delivery**: Clinics must submit verified visit records before redeeming vouchers
3. **Automated Processing**: Smart contracts handle voucher redemption automatically upon verification
4. **Eligibility Checks**: Oracle contract validates patient eligibility and visit records

## Architecture

The system consists of two main smart contracts:

### 1. Voucher Pool Contract
The core contract that manages the escrow of health funds and handles redemptions.

**Key Features:**
- Accept deposits from funding organizations
- Escrow funds securely until services are verified
- Process voucher redemptions for verified clinic visits
- Track total funds available and distributed
- Maintain audit trail of all transactions

### 2. Clinic Oracle Contract
Verification layer that validates service delivery and patient eligibility.

**Key Features:**
- Verify clinic visit records
- Validate vaccination logs
- Perform basic eligibility checks for patients
- Authorize voucher redemptions based on verification
- Maintain records of verified visits

## Use Cases

1. **Subsidized Clinic Visits**: Low-income patients receive free or reduced-cost medical consultations
2. **Vaccination Programs**: Support community vaccination initiatives with verified tracking
3. **Preventive Care**: Enable access to preventive healthcare services
4. **Emergency Care**: Provide emergency medical visit coverage for eligible individuals

## Benefits

- **For Patients**: Access to healthcare services without upfront payment
- **For Clinics**: Guaranteed payment for services provided to eligible patients
- **For Funders**: Transparent tracking of how funds are utilized
- **For Communities**: Improved public health outcomes through increased healthcare access

## Technical Details

- **Blockchain**: Stacks blockchain
- **Smart Contract Language**: Clarity
- **Contract Standards**: Follows Clarity best practices for security and efficiency

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm (for testing)

### Installation

```bash
# Clone the repository
git clone https://github.com/rosemary65926-source/Community-Health-Vouchers.git

# Navigate to project directory
cd Community-Health-Vouchers

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Start local development environment
clarinet integrate
```

## Contract Interaction

### Voucher Pool
- Funders can deposit STX tokens to the pool
- Clinics submit redemption requests with visit records
- Automated disbursement upon oracle verification

### Clinic Oracle
- Authorized verifiers can validate visit records
- Eligibility checks performed before approval
- Verification results trigger voucher redemption

## Security Considerations

- Only authorized clinics can submit redemption requests
- All redemptions require oracle verification
- Funds remain in escrow until verification is complete
- Audit logs maintained for all transactions

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License

## Contact

For questions or support, please open an issue on GitHub.

---

**Disclaimer**: This is a demonstration project. Always conduct thorough security audits before deploying smart contracts to production.
