pragma solidity >=0.8.2 <0.10.0;

import {Test, console} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannelHandlerWithReject} from "./ChannelHandlerWithRejectedCalls.sol";
import {PaymentChannelHandler} from "./ChannelHandler.sol";

contract PaymentChannelInvariantTest is Test {
    PaymentChannelHandlerWithReject handler;

    function setUp() public {
        handler = new PaymentChannelHandlerWithReject();

        targetContract(address(handler));

        bytes4[] memory selectors = new bytes4[](3);
        selectors[0] = PaymentChannelHandlerWithReject.HdepositWError.selector;
        selectors[1] = PaymentChannelHandler.roll.selector;
        selectors[2] = PaymentChannelHandlerWithReject.HpayWError.selector;
        targetSelector(FuzzSelector({addr: address(handler), selectors: selectors}));
    }

    function invariant_ChannelBalances() public view {
        assertEq(handler._ghostBalanceAlice(), handler.GetChannel().GetCoinsAlice());
        assertEq(handler._ghostBalanceBob(), handler.GetChannel().GetCoinsBob());
    }

    function invariant_SequenceNumber() public view {
        assertEq(handler._ghostSequence(), handler.GetChannel().GetSequence());
    }

    function afterInvariant() public {
        console.log("Invariant test finished", handler._numCalls());
        handler.close();
        assertEq(handler._ghostBalanceAlice(), handler.GetAliceOnChainBalance());
        assertEq(handler._ghostBalanceBob(), handler.GetBobOnChainBalance());
    }
}