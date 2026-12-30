pragma solidity >=0.8.2 <0.10.0;

import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";
import {PaymentChannelTest} from "./PaymentChannelTest.sol";

contract PaymentChannelHandler is PaymentChannelTest
{
    uint256 public _ghostBalanceAlice;
    uint256 public _ghostBalanceBob;
    uint256 public _ghostDisputePeriod;
    uint256 public _ghostSequence;
    uint256 public _numCalls;

    constructor ()
    {
        _aliceWallet = vm.createWallet("alice");
	    _bobWallet = vm.createWallet("bob");
        _charlieWallet = vm.createWallet("charlie");

        _channel = new PaymentChannel(_aliceWallet.addr, _bobWallet.addr);
        _ghostDisputePeriod = vm.randomUint(300, 300 * 24 * 7 * 30);
        vm.roll(vm.randomUint(0, 1000000));

        init(_ghostDisputePeriod);
        _numCalls = 0;
    }

    function roll(uint256 x) public {
        vm.roll(vm.getBlockNumber() + bound(x, 1, 10));
        _numCalls++;
    }

    function GetChannel() external view returns (PaymentChannel)
    {
        return _channel;
    }

    function GetAliceOnChainBalance() external view returns (uint256) {
        return _aliceWallet.addr.balance;
    }

    function GetBobOnChainBalance() external view returns (uint256) {
        return _bobWallet.addr.balance;
    }

    function Hdeposit(bool isAlice, uint256 coins, uint256 sequenceIncr) public {
        Vm.Wallet memory sender = isAlice ? _aliceWallet : _bobWallet;
        uint256 seqIncrement = bound(sequenceIncr, 1, 100);
        uint256 coinsDeposit = bound(coins, 1, 1 ether);
        deposit(sender, _channel.GetSequence() + seqIncrement, coinsDeposit);
        _ghostSequence += seqIncrement;
        if (isAlice) {
            _ghostBalanceAlice += coinsDeposit;
        } else
        {
            _ghostBalanceBob += coinsDeposit;
        }
        _numCalls++;
    }

    function Hpay(bool isAlice, uint256 coins, uint256 sequenceIncr) public {
        if (isAlice && _channel.GetCoinsAlice() < 1) return;
        if (!isAlice && _channel.GetCoinsBob() < 1) return;

        Vm.Wallet memory sender = isAlice ? _aliceWallet : _bobWallet;
        uint256 seqIncrement = bound(sequenceIncr, 1, 100);

        uint256 coinsPay = isAlice ? bound(coins, 1, _channel.GetCoinsAlice()) : bound(coins, 1, _channel.GetCoinsBob());
        uint256 coinsBob = isAlice ? _channel.GetCoinsBob() + coinsPay : _channel.GetCoinsBob() - coinsPay;
        uint256 coinsAlice = isAlice ? _channel.GetCoinsAlice() - coinsPay : _channel.GetCoinsAlice() + coinsPay;

        pay(sender, _channel.GetSequence() + seqIncrement, coinsAlice, coinsBob);

        _ghostSequence += seqIncrement;
        _ghostBalanceAlice = isAlice ? _ghostBalanceAlice - coinsPay : _ghostBalanceAlice + coinsPay;
        _ghostBalanceBob = isAlice ? _ghostBalanceBob + coinsPay : _ghostBalanceBob - coinsPay;
        _numCalls++;
    }

    function close() public {
        Vm.Wallet memory sender = vm.randomBool() ? _aliceWallet : _bobWallet;

        if (vm.randomBool())
        {
            bilateralClose(sender, _channel.GetSequence() + 1, _channel.GetCoinsAlice(), _channel.GetCoinsBob());
        } else
        {
            unilateralClose(sender);
            vm.roll(vm.getBlockNumber() + _ghostDisputePeriod + 1);
            unilateralPayout(sender);
        }

        if (_channel.GetCoinsAlice() > 0) {
            vm.prank(_aliceWallet.addr);
		    _channel.payout();
        }

        if (_channel.GetCoinsBob() > 0) {
            vm.prank(_bobWallet.addr);
		    _channel.payout();
        }
        

		
        
    }
}