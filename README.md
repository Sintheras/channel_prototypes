# channel_prototypes

This repository contains Layer 2 constructions for the purpose of research.
None of the contracts written here are audited. Do not deploy on mainnet.

## A payment channel construction in Solidity
A bi-directional two-party payment channel.
Design and handling of contestation derived from [General State Channel Networks](https://dl.acm.org/doi/pdf/10.1145/3243734.3243856) (Dziembowski et al., CCS'18).

Work in progress.

### Overview

In the following, the two channel participants are called Alice and Bob.
Both parties deposit coins into the channel. The channel's state is the distribution of these coins between both parties.
The channel's state can be updated through the Update function which requires submission of a new state, signed by both parties.
Upon closure of the channel, its coins are withdrawn by both parties according to the coin distribution in the latest state.

### Channel State
The state of the channel consists of
- The channel state, i.e. CREATED, OPEN, CONTESTED, CLOSED
- A strictly increasing sequence number
- The coin balances of Alice and Bob
- The duration of the contestation period
- The start of the contestation period

Any state change is required to be agreed on by both Alice and Bob through their signatures.
An exception to this is a unilateral closure of the channel which can be contested during a contestation period.

### Contract Lifecycle
1. Deployment: Constructor requires two adresses, from Alice and Bob, and sets the channel state to CREATED
2. Initialization: Declare the duration of the contestation period and setting the channel state to OPEN
3. The two parties can now perform offchain payments by signing state updates of form **(sequenceNumber, Alice's coins, Bob's coins, closeFlag)**
⋅⋅⋅⋅* where sequence number is strictly increasing and a nonce.
⋅⋅⋅⋅* Alice's coins and Bob's coins declare how the channel's coins are distributed between both parties
⋅⋅⋅⋅* the closeFlag is set to true if and only if both parties intend to close the channel in this state
4. Update: Requires submission of a valid state update. Sets the channel's internal state to be equal to that state update.
5. Closure: Close the channel
⋅⋅⋅⋅1. Bilateral closure by submitting a state update with the closeFlag set to true. The channel is set to state CLOSED.
⋅⋅⋅⋅2. Unilateral closure submitted by one party and which does not require to be signed by both participants. Can be contested by the counterparty through submission of a state update with a higher sequence number compared to the sequence number stored in the channel's state. The channel is set to state CONTESTED. Note that the channel is closed with the latest state registered with it. Thus, a honest participant must submit their latest state using *Update* first.
6. Expired close: If the cannel is in state CONTESTED and after expiration of the contestation period, the channel's state is set to CLOSED.
6. Payout: If the channel is in state CLOSED, each party separately withdraws their funds.


### Assumptions
1. At least one party is acting honestly. Note that security properties are defined only for honest parties.
2. Both parties are always online and observe the blockchain for changes to the contract, notably for unilateral closures.
3. The contestation period is chosen such that it is larger than the time it requires for a party to (1) observe a unilateral closure, (2) create and submit a contestation transaction and have it be confirmed by the blockchain.
4. A signature can be forged with at most negligible probability.

5. A honest user only signs state updates that would be accepted by the contract from their point of view. This includes not signing states where the sequence number is too low or the sum of coin balances does not match the amount of coins deposited. 

### Security Properties and Tests
TODO

### How to build

Prerequisites
```
forge Version 1.11.0
Symbolic tests: forge Version: 1.11.1-nightly
```

Clone the repository 
```
git clone --recursive-submodules
```
Build and run tests
```
Build: forge build
Tests: forge test
Include symbolic tests: forge test --symbolic
```

## Future Work
- Extend the Payment Channel construction to a State Channel, parametrizable through sub-contracts
- Extend the Payment Channel construction to enable Channel Networks