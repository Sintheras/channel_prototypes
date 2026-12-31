pragma solidity >=0.8.2 <0.10.0;

import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";
import {PaymentChannelTest} from "./PaymentChannelTest.sol";

contract PaymentChannelFuzzTest is PaymentChannelTest {
	
	function testFuzz_ChannelInitFuzz(uint256 contestationPeriod) public {
		
		uint256 minPeriod = 300;
        uint256 maxPeriod = 300 * 24 * 365;
        assertEq(_channel.GetState(), 0);
        
		if (contestationPeriod < minPeriod)
        {
            vm.expectRevert("Contestation period too low");    
        }

        if (contestationPeriod > maxPeriod)
        {
            vm.expectRevert("Contestation period too large");    
        }  
		
        init(contestationPeriod);

        if (contestationPeriod < minPeriod || contestationPeriod > maxPeriod)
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

    function testFuzz_DepositFuzz(uint256 sequence, uint256 coins, bool isAlice, uint256 failure) public {
        init(600);

        uint256 coinsAlice = 0;
        uint256 coinsBob = 0;
        Vm.Wallet memory charlieWallet = vm.createWallet("charlie");
        address contractAddr = charlieWallet.addr;

        if (isAlice)
        {
            coinsAlice = coins;
            vm.deal(_aliceWallet.addr, coins);
        }
        else
        {
            coinsBob = coins;            
            vm.deal(_bobWallet.addr, coins);
        }

        if (failure % 4 != 0) contractAddr = address(_channel);

		bytes memory m = abi.encodePacked(sequence, contractAddr, block.chainid, coinsAlice, coinsBob, false);
		bytes memory sigAlice = (failure % 5 != 0) ? sign(_aliceWallet, m) : sign(charlieWallet, m);
		bytes memory sigBob = (failure % 6 != 0) ? sign(_bobWallet, m) : sign(charlieWallet, m);

        if (failure % 7 == 0)
        {
            vm.prank(charlieWallet.addr);
        } else if (isAlice) {
            vm.prank(_aliceWallet.addr);
        } else {
            vm.prank(_bobWallet.addr);
        }

        if (sequence < 1 || coins < 1 || failure % 4 == 0 || failure % 5 == 0 || failure % 6 == 0 || failure % 7 == 0) vm.expectRevert();        

		_channel.deposit{value : coins}(sequence, contractAddr, block.chainid, coinsAlice, coinsBob, sigAlice, sigBob);
        
    }

}