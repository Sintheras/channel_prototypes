// SPDX-License-Identifier: MIT

pragma solidity >=0.8.2 <0.10.0;

contract PaymentChannel
{
    event SequenceNonceChange(uint256 oldSequence, uint256 newSequence);
    event BalanceDistributionChange(uint256 oldAlice, uint256 oldBob, uint256 newAlice, uint256 newBob);
    event DepositedCoinsChange(uint256 oldDeposits, uint256 newDeposits);

    address private immutable _alice;
    address private immutable _bob;
    address private _unilateralCloser;

    uint256 private _sequence;
    uint256 private _timeoutDuration;
    uint256 private _contestTimeout;

    mapping(address => uint256) private _coinBalance;
	
	uint256 constant HALF_ORDER =
    0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0;

    ChannelState _state;

    // States of channel's state machine
    enum ChannelState {
        Created, // 0
        Open, // 1
        Contesting, // 2
        Closed // 3
    }

    constructor(address alice, address bob)
    {
        require(alice != address(0) && bob != address(0), "Participant address is 0.");
        _alice = alice;
        _bob = bob;
        _state = ChannelState.Created;
    }

    function deposit(uint256 sequence, address contractAddr, uint256 chainId, uint256 coinsAlice, uint256 coinsBob, bytes calldata sigAlice, bytes calldata sigBob) external payable 
    {
        require(_state == ChannelState.Open, "Channel must be open.");
        require(msg.value > 0, "Insufficient amount deposited.");  

        uint256 oldDeposits = _coinBalance[address(this)];
        // incorrect linter warning does not recognize emitted events below.
        // forge-lint: disable-next-line(missing-events-access-control)
        _coinBalance[address(this)] += msg.value;      

        verify(sequence, contractAddr, chainId, coinsAlice, coinsBob, false, sigAlice, sigBob);
        stateChange(sequence, coinsAlice, coinsBob);

        emit DepositedCoinsChange(oldDeposits, _coinBalance[address(this)]);
    }

    function GetState() external view returns (uint256)
    {
        return uint256(_state);
    }

    function GetSequence() external view returns (uint256)
    {
        return uint256(_sequence);
    }

    function GetCoinsAlice() external view returns (uint256)
    {
        return uint256(_coinBalance[_alice]);
    }

    function GetCoinsBob() external view returns (uint256)
    {
        return uint256(_coinBalance[_bob]);
    }

    function init(address contractAddr, uint256 timeoutDuration, bytes calldata sigAlice, bytes calldata sigBob) external
    {        
        require(contractAddr == address(this), "Incorrect contract address");
        require(timeoutDuration >= 300, "Contestation period too low"); // 12 seconds per block. 1 hour: 3600 seconds => 300 blocks per hour. Require min contestation period of 1 hour.
        require(timeoutDuration <= 300 * 24 * 365, "Contestation period too large"); // at most 1 year
        require(_state == ChannelState.Created, "Initialization in wrong channel state");

        // signatures must sign (alice's address, bob's address, contract address, timeout duration)
        bytes32 message = prefixed(keccak256(abi.encodePacked(_alice, _bob, contractAddr, block.chainid, timeoutDuration)));
        require(recoverSigner(message, sigAlice) == _alice, "Invalid Signature from Alice.");
        require(recoverSigner(message, sigBob) == _bob, "Invalid Signature from Bob.");
        
        _sequence = 0;
        
        _coinBalance[_alice] = 0;
        _coinBalance[_bob] = 0;
        _contestTimeout = 0;

        _timeoutDuration = timeoutDuration;
        _contestTimeout = 0;

        _state = ChannelState.Open;
    }

    function Update(uint256 sequence, address contractAddr, uint256 chainId, uint256 coinsAlice, uint256 coinsBob, bytes calldata sigAlice, bytes calldata sigBob) external
    {
        require(_state == ChannelState.Open, "Channel must be open.");
        verify(sequence, contractAddr, chainId, coinsAlice, coinsBob, false, sigAlice, sigBob);
        stateChange(sequence, coinsAlice, coinsBob);
    }

    function BilateralClose(uint256 sequence, address contractAddr, uint256 chainId, uint256 coinsAlice, uint256 coinsBob, bytes calldata sigAlice, bytes calldata sigBob) external
    {
        require(_state == ChannelState.Open || _state == ChannelState.Contesting, "Channel must be open or contested.");
        if (_state == ChannelState.Contesting) require(msg.sender != _unilateralCloser, "Channel cannot be closed by contester.");

        verify(sequence, contractAddr, chainId, coinsAlice, coinsBob, true, sigAlice, sigBob);
        stateChange(sequence, coinsAlice, coinsBob);
        close();
    }

    function UnilateralClose() external
    {
        require(_state == ChannelState.Open, "Channel must be open.");
        // Sender must be channel participant
        require(msg.sender == _alice || msg.sender == _bob, "Sender is not channel participant.");
        _contestTimeout = block.number + _timeoutDuration;
        _state = ChannelState.Contesting;
        _unilateralCloser = msg.sender;
    }

    function expiredClose() external 
    {
        require(_state == ChannelState.Contesting, "Channel not in contestation.");
        require(block.number >= _contestTimeout, "Contestation period not yet expired.");

        close();
    }

    function contestClose(uint256 sequence, address contractAddr, uint256 chainId, uint256 coinsAlice, uint256 coinsBob, bytes calldata sigAlice, bytes calldata sigBob) external
    {
        require(_state == ChannelState.Contesting, "Channel not in contestation.");
        require(msg.sender != _unilateralCloser, "Channel cannot be closed by contester.");

        verify(sequence, contractAddr, chainId, coinsAlice, coinsBob, false, sigAlice, sigBob);
        stateChange(sequence, coinsAlice, coinsBob);
        close();
    }

    function payout() public {
        require (_state == ChannelState.Closed, "Payout only after channel closure.");

        address sender = msg.sender;

        // Sender must be channel participant
        require(msg.sender == _alice || msg.sender == _bob, "Sender is not channel participant.");

        uint256 coins = _coinBalance[sender];

        uint256 oldAlice = _coinBalance[_alice];
        uint256 oldBob = _coinBalance[_bob];

        // Sender must have coins in the channel
        require(coins > 0, "No coins to payout");

        // incorrect linter warning does not recognize emitted events below.
        // forge-lint: disable-next-line(missing-events-access-control)
        _coinBalance[sender] = 0;

        emit BalanceDistributionChange(oldAlice, oldBob, _coinBalance[_alice], _coinBalance[_bob]);
		
        (bool success, bytes memory ret) = sender.call{value : coins}("");

        require(success, string.concat("Error sending coins to requester: ", string(ret)));
    }

    /// Signature methods from https://docs.soliditylang.org/en/v0.8.7/solidity-by-example.html#creating-and-verifying-signatures
    
    function splitSignature(bytes memory sig)
        internal
        pure
        returns (uint8 v, bytes32 r, bytes32 s)
    {
        require(sig.length == 65);

        assembly {
            // first 32 bytes, after the length prefix.
            r := mload(add(sig, 32))
            // second 32 bytes.
            s := mload(add(sig, 64))
            // final byte (first byte of the next 32 bytes).
            v := byte(0, mload(add(sig, 96)))
        }

        return (v, r, s);
    }

    /// builds a prefixed hash to mimic the behavior of eth_sign.
    function prefixed(bytes32 hash) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", hash));
    }

    function recoverSigner(bytes32 message, bytes memory sig) 
        internal
        pure
        returns (address) 
    {
        (uint8 v, bytes32 r, bytes32 s) = splitSignature(sig);
		
		require(uint256(s) <= HALF_ORDER, "invalid signature s"); // https://www.getfoundry.sh/forge/linting/ecrecover
        return ecrecover(message, v, r, s);
    }

    /// End of signature methods

    function verify(uint256 sequence, address contractAddr, uint256 chainId, uint256 coinsAlice, uint256 coinsBob, bool isClose, bytes calldata sigAlice, bytes calldata sigBob) private view
    {
        // Sender must be channel participant
        require(msg.sender == _alice || msg.sender == _bob, "Sender is not channel participant.");

        // sequence must be larger than current _sequence
        require(sequence > _sequence, "Sequence number invalid. Too low.");

        // must be this contract
        require (contractAddr == address(this), "Wrong contract address.");

        // must be correct chain
        require (block.chainid == chainId, "Wrong chain id.");

        // sum of coins must be equal to deposited coins
        // contract itself can contain more coins, e.g. as target of a selfdestruct https://docs.soliditylang.org/en/latest/contracts.html
        require(coinsAlice + coinsBob == _coinBalance[address(this)], "Balances do not match coins in contract.");

        // No negative balances, as coinsAlice and coinsBob are uint256

        // signatures must sign (sequence nonce, contract address, coins of Alice, coins of Bob, flag whether this is a bilateral close)
        bytes32 message = prefixed(keccak256(abi.encodePacked(sequence, contractAddr, block.chainid, coinsAlice, coinsBob, isClose)));
        require(recoverSigner(message, sigAlice) == _alice, "Invalid Signature from Alice.");
        require(recoverSigner(message, sigBob) == _bob, "Invalid Signature from Bob.");
    }

    function stateChange(uint256 sequence, uint256 coinsAlice, uint256 coinsBob) private
    {
	    uint256 oldSequence = _sequence;
        uint256 oldAlice = _coinBalance[_alice];
        uint256 oldBob = _coinBalance[_bob];
        _sequence = sequence;
        // incorrect linter warning does not recognize emitted events below.
        // forge-lint: disable-next-line(missing-events-access-control)
        _coinBalance[_alice] = coinsAlice;
        _coinBalance[_bob] = coinsBob;
		
		emit SequenceNonceChange(oldSequence, sequence);
        emit BalanceDistributionChange(oldAlice, oldBob, _coinBalance[_alice], _coinBalance[_bob]);
    }

    function close() private 
    {
	    _state = ChannelState.Closed; // State Change before payment to avoid reentrancy attacks
        
    }
}