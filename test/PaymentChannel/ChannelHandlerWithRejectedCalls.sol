pragma solidity >=0.8.2 <0.10.0;

import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";
import {PaymentChannelTest} from "./PaymentChannelTest.sol";
import {PaymentChannelHandler} from "./ChannelHandler.sol";

contract PaymentChannelHandlerWithReject is PaymentChannelHandler
{
    function HdepositWError(bool isAlice, uint256 coins, uint256 sequence, bool canSeqError) public {
        Vm.Wallet memory sender = isAlice ? _aliceWallet : _bobWallet;
        uint256 sequenceNo;
        if (canSeqError)
        {
            sequenceNo = _channel.GetSequence() + bound(sequence, 1, 10);
        } else {
            sequenceNo = bound(sequence, 1, 1000000);
        }
        uint256 coinsDeposit = bound(coins, 1, 1 ether);
        deposit(sender, sequenceNo, coinsDeposit);
        _ghostSequence = sequenceNo > _ghostSequence ? sequenceNo : _ghostSequence;
        if (isAlice) {
            _ghostBalanceAlice += coinsDeposit;
        } else
        {
            _ghostBalanceBob += coinsDeposit;
        }
        _numCalls++;
    }

    function HpayWError(bool isAlice, uint256 coins, uint256 sequence, bool canSeqError) public {
        Vm.Wallet memory sender = isAlice ? _aliceWallet : _bobWallet;
        uint256 sequenceNo;
        if (canSeqError)
        {
            sequenceNo = _channel.GetSequence() + bound(sequence, 1, 10);
        } else {
            sequenceNo = bound(sequence, 1, 1000000);
        }

        uint256 coinsBob = isAlice ? _channel.GetCoinsBob() + coins : _channel.GetCoinsBob() - coins;
        uint256 coinsAlice = isAlice ? _channel.GetCoinsAlice() - coins : _channel.GetCoinsAlice() + coins;

        pay(sender, sequenceNo, coinsAlice, coinsBob);

        _ghostSequence = sequenceNo > _ghostSequence ? sequenceNo : _ghostSequence;
        _ghostBalanceAlice = isAlice ? _ghostBalanceAlice - coins : _ghostBalanceAlice + coins;
        _ghostBalanceBob = isAlice ? _ghostBalanceBob + coins : _ghostBalanceBob - coins;
        _numCalls++;
    }

}