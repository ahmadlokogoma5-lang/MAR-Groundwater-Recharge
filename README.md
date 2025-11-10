# MAR-Groundwater-Recharge

A blockchain-based system for managed aquifer recharge (MAR) accounting and water banking credit management.

## Overview

The MAR-Groundwater-Recharge system provides a transparent, auditable framework for tracking groundwater recharge operations, monitoring water quality and quantity, and issuing water banking credits. This smart contract platform enables water managers, operators, and communities to participate in sustainable aquifer management.

## System Description

Managed Aquifer Recharge (MAR) is a critical water management strategy that intentionally replenishes groundwater supplies through controlled infiltration or injection. This system digitizes MAR operations by creating an immutable record of:

- **Recharge Infrastructure**: Basins, spreading grounds, and injection wells
- **Real-time Monitoring**: Sensor data for stage, flow, and water quality
- **Accounting**: Net infiltration calculations with losses and return flows
- **Incentives**: Performance-based payments for verified recharge volumes
- **Community Engagement**: Citizen science monitoring and data validation

## Smart Contracts

### 1. project-registry
**Purpose**: Register basins, spreading grounds, and injection wells

The project registry maintains a comprehensive inventory of MAR infrastructure including:
- Geographic location and operational parameters
- Facility type and capacity specifications
- Operator information and permissions
- Facility status and operational history

### 2. hydromet-oracle
**Purpose**: Stage, flow, and conductivity sensors for inflow and recovery

Processes and validates hydrometric data from field sensors:
- Stage (water level) measurements
- Flow rate monitoring for inflow and recovery
- Electrical conductivity for water quality tracking
- Timestamp verification and data integrity checks

### 3. recharge-accounting
**Purpose**: Net infiltration and storage change with losses and return flow

Calculates verified recharge volumes by accounting for:
- Gross inflow volumes
- Evaporation and seepage losses
- Return flow and surface runoff
- Net aquifer storage increase
- Water balance reconciliation

### 4. performance-payments
**Purpose**: Pay per verified AF of recharge under specified water quality

Manages incentive payments based on:
- Verified acre-feet (AF) of aquifer recharge
- Water quality compliance (conductivity, turbidity, etc.)
- Payment rate schedules
- Recipient verification and disbursement

### 5. community-monitoring
**Purpose**: Citizen well readings and field sampling rewards

Enables community participation through:
- Well water level observations
- Field sampling data submission
- Data quality validation
- Reward distribution for verified contributions

## Key Features

- **Transparent Accounting**: All recharge volumes, water quality data, and credit awards are recorded on-chain
- **Automated Verification**: Smart contracts validate sensor data and calculate net recharge
- **Performance Incentives**: Automated payments based on verified recharge volumes
- **Community Participation**: Rewards for citizen science contributions
- **Water Quality Tracking**: Continuous monitoring ensures recharge water meets standards
- **Audit Trail**: Complete history of operations, measurements, and transactions

## Use Cases

1. **Water Districts**: Track and verify MAR operations for regulatory reporting
2. **Environmental Credits**: Issue and trade water banking credits
3. **Grant Management**: Automate performance-based funding disbursement
4. **Public Transparency**: Provide stakeholders real-time access to recharge data
5. **Research**: Aggregate data for hydrogeological studies and modeling

## Technical Details

- **Platform**: Stacks blockchain using Clarity smart contracts
- **Data Types**: Unsigned integers for volumes, signed integers for elevations
- **Storage**: On-chain registry and measurement records
- **Integration**: Compatible with IoT sensors and monitoring networks

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation

```bash
git clone <repository-url>
cd MAR-Groundwater-Recharge
npm install
```

### Testing

```bash
clarinet check
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## Contributing

Contributions are welcome! Please submit pull requests with:
- Clear descriptions of changes
- Test coverage for new features
- Documentation updates

## License

This project is open source and available under the MIT License.

## Contact

For questions about MAR operations or system implementation, please open an issue in the repository.

## Acknowledgments

This system supports sustainable water management practices and community-based monitoring efforts for long-term aquifer protection and water security.
