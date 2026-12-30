pragma solidity >=0.8.2 <0.10.0;

import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";
import {PaymentChannelTest} from "./PaymentChannelTest.sol";

contract PaymentChannelFuzzTest is PaymentChannelTest {
	
	function testFuzz_ChannelInitFuzz(uint256 contestationPeriod) public {
		
		uint256 minPeriod = 300;
        assertEq(_channel.GetState(), 0);
        
		if (contestationPeriod < minPeriod)
        {
            vm.expectRevert("Contestation period too low");    
        }     
		
        init(contestationPeriod);

        if (contestationPeriod < minPeriod)
        {
            assertEq(_channel.GetState(), 0);
        }
        else
        {
            assertEq(_channel.GetState(), 1);
            
        }
        assertEq(_channel.GetCoinsAlice(), 0);
        assertEq(_channel.GetCoinsBob(), 0);
        assertEq(_channel.GetSequence(), 0);
        
	}

}