pragma solidity >=0.8.2 <0.9.0;

import {Test} from "forge-std/Test.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";

contract PaymentChannelTest is Test {
    PaymentChannel _channel;
    address private _alice;
    address private _bob;

function beforeEach() public {
    _alice = makeAddr("alice");
    _bob = makeAddr("bob");
    _channel = new PaymentChannel(_alice, _bob);
}

    function test_Compile() public pure {
	    assertTrue(true);
    }

}