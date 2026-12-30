pragma solidity >=0.8.2 <0.10.0;

import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";
import {PaymentChannelTest} from "./PaymentChannelTest.sol";

contract PaymentChannelEdgeTest is PaymentChannelTest {

    function test_Compile() public pure {
	    assertTrue(true);
    }
	
	function test_ContestationPeriodEdgeCases() public {
	
		uint256 minPeriod = 300;
		vm.expectRevert("Contestation period too low");
		init(0);
		
		vm.expectRevert("Contestation period too low");
		init(minPeriod - 1);
		
		init(minPeriod);
	}

	function test_update() public {
		init(600);


	}

}