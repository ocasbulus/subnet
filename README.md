SubNet is a decentralized subscription management system built on the Stacks blockchain using Clarity smart contracts. It enables automatic subscription services with flexible pricing, duration management, and renewal capabilities.

## Overview

SubNet provides a complete subscription management solution that allows:
- Service providers to create and manage subscription plans
- Users to subscribe to services with automatic renewals
- Flexible pricing models (fixed, tiered, usage-based)
- Subscription lifecycle management (active, expired, cancelled)
- Revenue collection and distribution

## Features

### Core Functionality
- **Plan Management**: Create, update, and deactivate subscription plans
- **Subscription Lifecycle**: Subscribe, renew, cancel, and manage subscriptions
- **Automatic Renewals**: Built-in renewal logic with expiration tracking
- **Payment Processing**: Secure STX token handling for payments
- **Access Control**: Role-based permissions for service providers

### Subscription Types
- **Fixed Plans**: Set price for fixed duration
- **Tiered Plans**: Multiple pricing levels with different features
- **Usage-Based**: Pay-per-use with consumption tracking
- **Trial Periods**: Free trial support with automatic conversion

### Administrative Features
- **Provider Dashboard**: Manage all subscription plans and subscribers
- **Revenue Tracking**: Monitor earnings and subscription metrics
- **Subscriber Management**: View and manage subscriber base
- **Plan Analytics**: Track plan performance and usage

## Contract Architecture

### Data Structures
- **Plans**: Store subscription plan details (price, duration, features)
- **Subscriptions**: Track individual user subscriptions
- **Providers**: Manage service provider information
- **Usage Tracking**: Monitor consumption for usage-based plans

### Key Functions
- `create-plan`: Create new subscription plans
- `subscribe`: Subscribe users to plans
- `renew-subscription`: Handle subscription renewals
- `cancel-subscription`: Cancel active subscriptions
- `update-plan`: Modify existing plans
- `check-subscription-status`: Verify subscription validity

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Basic understanding of Clarity smart contracts

### Installation
```bash
git clone <repository-url>
cd subnet
clarinet check
```

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```

## Usage Examples

### Creating a Subscription Plan
```clarity
(contract-call? .subscription-manager create-plan 
    "Premium Plan" 
    u1000000 ; 1 STX price
    u86400   ; 24 hours duration
    "Premium features access")
```

### Subscribing to a Plan
```clarity
(contract-call? .subscription-manager subscribe u1 ; plan ID
    tx-sender) ; subscriber
```

### Checking Subscription Status
```clarity
(contract-call? .subscription-manager get-subscription-status 
    tx-sender u1) ; user and plan ID
```

## Plan Types

### Fixed Duration Plans
- Set price and duration
- Automatic renewal at expiration
- Fixed feature set

### Usage-Based Plans
- Pay per consumption unit
- Flexible usage tracking
- Consumption limits

### Tiered Plans
- Multiple service levels
- Upgrade/downgrade capability
- Feature differentiation

## Security Features

- **Access Control**: Only authorized providers can create plans
- **Input Validation**: All inputs are validated for safety
- **Overflow Protection**: Safe arithmetic operations
- **State Consistency**: Atomic operations ensure data integrity

## Error Handling

The contract includes comprehensive error handling:
- Invalid plan IDs
- Insufficient funds
- Expired subscriptions
- Unauthorized access
- Invalid input parameters

## Events and Notifications

SubNet emits events for:
- New subscriptions
- Renewals
- Cancellations
- Plan updates
- Payment processing

## Roadmap

- [ ] Multi-token payment support
- [ ] Subscription gifting
- [ ] Bulk subscription management
- [ ] Integration with external services
- [ ] Advanced analytics dashboard

## Contributing

Please read our contributing guidelines before submitting pull requests.

## License

MIT License - see LICENSE file for details.

## Support

For support and questions, please create an issue in the GitHub repository.