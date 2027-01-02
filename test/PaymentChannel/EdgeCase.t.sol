pragma solidity >=0.8.2 <0.10.0;

import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";
import {PaymentChannelTest} from "./PaymentChannelTest.sol";

contract PaymentChannelEdgeTest is PaymentChannelTest {
	
	function test_ContestationPeriodEdgeCases() public {
	
		uint256 minPeriod = 300;
		vm.expectRevert("Contestation period too low");
		init(0);
		
		vm.expectRevert("Contestation period too low");
		init(minPeriod - 1);
		
		init(minPeriod);
	}

	function test_wrongSig() public {

	}

	function test_wrongContractChain() public {

	}

	function test_incorrectBalance() public
	{
		uint256 contestationDuration = 400;
		uint256 sequence = 0;
		init(contestationDuration);
		deposit(_aliceWallet, ++sequence, 10);
		deposit(_bobWallet, ++sequence, 10);

		vm.expectRevert("Balances do not match coins in contract.");
		pay(_aliceWallet, ++sequence, 5, 5);
	}

	// Bilateral contest submitted, but unilateral contest transaction processed by ledger first
	function test_unilateralBilateralContest() public
	{
		uint256 contestationDuration = 400;
		uint256 sequence = 0;
		init(contestationDuration);
		deposit(_aliceWallet, ++sequence, 10);
		deposit(_bobWallet, ++sequence, 10);

		unilateralClose(_aliceWallet);
		bilateralClose(_bobWallet, ++sequence, 1, 19);

		vm.prank(_bobWallet.addr);
		_channel.payout();	
			
		vm.prank(_aliceWallet.addr);
		_channel.payout();

		assertEq(_aliceWallet.addr.balance, 1);
		assertEq(_bobWallet.addr.balance, 19);
	}

	function test_unilateralClose() public
	{
		uint256 contestationDuration = 400;

		// Close before channel open
		{
			vm.expectRevert("Channel must be open.");
			unilateralClose(_aliceWallet);
		}

		init(contestationDuration);
		uint256 sequence = 0;
		assertChState(1, 0, 0, 0);

		deposit(_aliceWallet, ++sequence, 100);
		deposit(_bobWallet, ++sequence, 100);

		assertEq(_aliceWallet.addr.balance, 0);
		assertEq(_bobWallet.addr.balance, 0);

		assertChState(1, sequence, 100, 100);

		pay(_aliceWallet, ++sequence, 150, 50);
		assertChState(1, sequence, 150, 50);

		assertEq(_aliceWallet.addr.balance, 0);
		assertEq(_bobWallet.addr.balance, 0);

		// Successful closure
		{
			assertEq(_aliceWallet.addr.balance, 0);
		    assertEq(_bobWallet.addr.balance, 0);
			vm.prank(_aliceWallet.addr);
			_channel.UnilateralClose();

			assertEq(_aliceWallet.addr.balance, 0);
		    assertEq(_bobWallet.addr.balance, 0);
			assertChState(2, sequence, 150, 50);

			// Contest by closer
			{
				uint256 aliceC = 50;
				uint256 bobC = 150;
				bytes memory m = abi.encodePacked(sequence, address(_channel), aliceC, bobC, false);
		        bytes memory sigAlice = sign(_aliceWallet, m);
		        bytes memory sigBob = sign(_bobWallet, m);

			    vm.prank(_aliceWallet.addr);
				vm.expectRevert("Channel cannot be closed by contester.");
			    _channel.contestClose(sequence, address(_channel), block.chainid, aliceC, bobC, sigAlice, sigBob);
			}

			// Replay Attack
			vm.expectRevert("Channel must be open.");
			vm.prank(_aliceWallet.addr);
			_channel.UnilateralClose();


			// Attempt closure before end of contestation period
			vm.expectRevert("Contestation period not yet expired.");
			vm.prank(_aliceWallet.addr);
			_channel.expiredClose();

			vm.roll(vm.getBlockNumber() + contestationDuration - 1);
			vm.expectRevert("Contestation period not yet expired.");
			vm.prank(_aliceWallet.addr);
			_channel.expiredClose();			
			
			// Successful closure
			vm.roll(vm.getBlockNumber() + 1);
			vm.prank(_bobWallet.addr);
			_channel.expiredClose();	
			
			vm.prank(_aliceWallet.addr);
			_channel.payout();

			vm.prank(_bobWallet.addr);
			_channel.payout();

			assertEq(_aliceWallet.addr.balance, 150);
		    assertEq(_bobWallet.addr.balance, 50);
			assertChState(3, sequence, 0, 0);

			// Replay Attack
			vm.expectRevert("Channel not in contestation.");
			vm.prank(_aliceWallet.addr);
			_channel.expiredClose();

			// Further interactions must be disallowed
			vm.expectRevert("Initialization in wrong channel state");
			init(contestationDuration);

			vm.expectRevert("Channel must be open.");
			this.deposit(_aliceWallet, ++sequence, 100);

			vm.expectRevert("Channel must be open.");
		    this.deposit(_bobWallet, ++sequence, 100);

			vm.expectRevert("Channel must be open.");
			pay(_aliceWallet, ++sequence, 150, 50);
		}

		
		// Late contest
		{
			bytes memory m = abi.encodePacked(sequence + 1, address(_channel), block.chainid, uint256(150),  uint256(50), false);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(_aliceWallet.addr);
			vm.expectRevert("Channel not in contestation.");			
			_channel.contestClose(sequence + 1, address(_channel), block.chainid, 150, 50, sigAlice, sigBob);	
		}
		
	}

	function test_contest() public
	{
		uint256 contestationDuration = 400;
		init(contestationDuration);
		uint256 sequence = 0;
		assertChState(1, 0, 0, 0);

		deposit(_aliceWallet, ++sequence, 100);
		deposit(_bobWallet, ++sequence, 100);

		assertEq(_aliceWallet.addr.balance, 0);
		assertEq(_bobWallet.addr.balance, 0);

		assertChState(1, sequence, 100, 100);

		pay(_aliceWallet, ++sequence, 150, 50);
		assertChState(1, sequence, 150, 50);

		assertEq(_aliceWallet.addr.balance, 0);
		assertEq(_bobWallet.addr.balance, 0);

		{
			vm.prank(_aliceWallet.addr);
			_channel.UnilateralClose();

			assertEq(_aliceWallet.addr.balance, 0);
		    assertEq(_bobWallet.addr.balance, 0);
			assertChState(2, sequence, 150, 50);
		}

		{
			bytes memory m = abi.encodePacked(++sequence, address(_channel), block.chainid, uint256(50),  uint256(150), false);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(_bobWallet.addr);			
			_channel.contestClose(sequence, address(_channel), block.chainid, 50, 150, sigAlice, sigBob);

			vm.prank(_aliceWallet.addr);
			_channel.payout();
			vm.prank(_bobWallet.addr);
			_channel.payout();

			assertEq(_aliceWallet.addr.balance, 50);
		    assertEq(_bobWallet.addr.balance, 150);
			assertChState(3, sequence, 0, 0);

			// Replay Attack
			vm.expectRevert("Channel not in contestation.");
			vm.prank(_aliceWallet.addr);
			_channel.contestClose(sequence, address(_channel), block.chainid, 50, 150, sigAlice, sigBob);

			// Further interactions must be disallowed
			vm.expectRevert("Initialization in wrong channel state");
			init(contestationDuration);

			vm.expectRevert("Channel must be open.");
			this.deposit(_aliceWallet, ++sequence, 100);

			vm.expectRevert("Channel must be open.");
		    this.deposit(_bobWallet, ++sequence, 100);

			vm.expectRevert("Channel must be open.");
			pay(_aliceWallet, ++sequence, 150, 50);		
		}
	}

	function test_bilateralClose() public
	{
		// Close before channel open
		{
			vm.expectRevert("Channel must be open or contested.");
			bilateralClose(_aliceWallet, 1, 10, 10);
		}

		init(600);

		uint256 sequence = 0;
		assertChState(1, 0, 0, 0);

		deposit(_aliceWallet, ++sequence, 100);
		deposit(_bobWallet, ++sequence, 100);

		assertEq(_aliceWallet.addr.balance, 0);
		assertEq(_bobWallet.addr.balance, 0);

		assertChState(1, sequence, 100, 100);

		pay(_aliceWallet, ++sequence, 150, 50);
		assertChState(1, sequence, 150, 50);

		assertEq(_aliceWallet.addr.balance, 0);
		assertEq(_bobWallet.addr.balance, 0);

		// Wrong contract address
		{
			vm.expectRevert("Wrong contract address.");
			address charlie = _charlieWallet.addr;
			bytes memory m = abi.encodePacked(sequence + 1, charlie, block.chainid, uint256(50),  uint256(150), true);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(_aliceWallet.addr);
			_channel.BilateralClose(sequence + 1, charlie, block.chainid, 50, 150, sigAlice, sigBob);
			assertChState(1, sequence, 150, 50);
		}

		// Did not increment sequence number
		{
			vm.expectRevert("Sequence number invalid. Too low.");
			bytes memory m = abi.encodePacked(sequence, address(_channel), block.chainid, uint256(50),  uint256(150), true);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(_aliceWallet.addr);
			_channel.BilateralClose(sequence, address(_channel), block.chainid, 50, 150, sigAlice, sigBob);
			assertChState(1, sequence, 150, 50);
		}

		// Low sequence number
		{
			vm.expectRevert("Sequence number invalid. Too low.");
			bytes memory m = abi.encodePacked(uint256(0), address(_channel), block.chainid, uint256(50),  uint256(150), true);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(_aliceWallet.addr);
			_channel.BilateralClose(uint256(0), address(_channel), block.chainid, 50, 150, sigAlice, sigBob);
			assertChState(1, sequence, 150, 50);
		}

		// Insufficient channel funds
		{
			vm.expectRevert("Balances do not match coins in contract.");
			bytes memory m = abi.encodePacked(sequence + 1, address(_channel), block.chainid, uint256(150),  uint256(150), true);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(_aliceWallet.addr);
			_channel.BilateralClose(sequence + 1, address(_channel), block.chainid, 150, 150, sigAlice, sigBob);
			assertChState(1, sequence, 150, 50);
		}

		// Invalid signature Bob
		{
			vm.expectRevert("Invalid Signature from Bob.");
			bytes memory m = abi.encodePacked(sequence + 1, address(_channel), block.chainid, uint256(50),  uint256(150), true);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_charlieWallet, m);

			vm.prank(_aliceWallet.addr);
			_channel.BilateralClose(sequence + 1, address(_channel), block.chainid, 50, 150, sigAlice, sigBob);
			assertChState(1, sequence, 150, 50);
		}

		// Invalid signature Alice
		{
			vm.expectRevert("Invalid Signature from Alice.");
			bytes memory m = abi.encodePacked(sequence + 1, address(_channel), block.chainid, uint256(50),  uint256(150), true);
		    bytes memory sigAlice = sign(_charlieWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(_aliceWallet.addr);
			_channel.BilateralClose(sequence + 1, address(_channel), block.chainid, 50, 150, sigAlice, sigBob);
			assertChState(1, sequence, 150, 50);
		}

		// Successful closure
		{
			bytes memory m = abi.encodePacked(++sequence, address(_channel), block.chainid, uint256(50),  uint256(150), true);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			assertEq(_aliceWallet.addr.balance, 0);
		    assertEq(_bobWallet.addr.balance, 0);
			vm.prank(_aliceWallet.addr);
			_channel.BilateralClose(sequence, address(_channel), block.chainid, 50, 150, sigAlice, sigBob);

			vm.prank(_aliceWallet.addr);
			_channel.payout();
			vm.prank(_bobWallet.addr);
			_channel.payout();

			assertEq(_aliceWallet.addr.balance, 50);
		    assertEq(_bobWallet.addr.balance, 150);
			assertChState(3, sequence, 0, 0);

			// Replay Attack
			vm.expectRevert("Channel must be open or contested.");
			vm.prank(_aliceWallet.addr);
			_channel.BilateralClose(sequence, address(_channel), block.chainid, 50, 150, sigAlice, sigBob);
		}

		// Further interactions must be disallowed
		vm.expectRevert("Initialization in wrong channel state");
		init(400);

		vm.expectRevert("Channel must be open.");
		this.deposit(_aliceWallet, ++sequence, 100);

		vm.expectRevert("Channel must be open.");
		this.deposit(_bobWallet, ++sequence, 100);

		vm.expectRevert("Channel must be open.");
		pay(_aliceWallet, ++sequence, 150, 50);
		
	}

	function test_pay() public {
		// Pay before channel open
		{
			vm.expectRevert("Channel must be open.");
			pay(_aliceWallet, 1, 0, 0);
		}

		init(600);

		uint256 sequence = 0;

		assertChState(1, 0, 0, 0);

		deposit(_aliceWallet, ++sequence, 100);
		deposit(_bobWallet, ++sequence, 100);

		assertChState(1, sequence, 100, 100);

		// Successful payments
		pay(_aliceWallet, ++sequence, 150, 50);
		assertChState(1, sequence, 150, 50);
		
		pay(_bobWallet, ++sequence, 50, 150);
		assertChState(1, sequence, 50, 150);

		// Payment by non-participant
		vm.expectRevert("Sender is not channel participant.");
		pay(vm.createWallet("charlie"), sequence + 1, 50, 150);
		assertChState(1, sequence, 50, 150);

		// Insufficient channel funds
		vm.expectRevert("Balances do not match coins in contract.");
		pay(_aliceWallet, sequence + 1, 51, 150);
		assertChState(1, sequence, 50, 150);

		// Sequence number does not increment
		vm.expectRevert("Sequence number invalid. Too low.");
		pay(_aliceWallet, sequence, 150, 150);
		assertChState(1, sequence, 50, 150);
		
		// Sequence number too low
		vm.expectRevert("Sequence number invalid. Too low.");
		pay(_aliceWallet, 0, 150, 150);
		assertChState(1, sequence, 50, 150);

		// Invalid signature Alice
		{
			vm.expectRevert("Invalid Signature from Alice.");
			bytes memory m = abi.encodePacked(sequence + 1, address(_channel), block.chainid, uint256(50),  uint256(150), false);
		    bytes memory sigAlice = sign(_charlieWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(_aliceWallet.addr);
			_channel.Update(sequence + 1, address(_channel), block.chainid, 50,  150, sigAlice, sigBob);
			assertChState(1, sequence, 50, 150);
		}

		// Invalid signature Bob
		{
			vm.expectRevert("Invalid Signature from Bob.");
			bytes memory m = abi.encodePacked(sequence + 1, address(_channel), block.chainid, uint256(50),  uint256(150), false);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_charlieWallet, m);

			vm.prank(_bobWallet.addr);
			_channel.Update(sequence + 1, address(_channel), block.chainid, 50, 150,  sigAlice, sigBob);
			assertChState(1, sequence, 50, 150);
		}

		// Replay attack
		{
			bytes memory m = abi.encodePacked(++sequence, address(_channel), block.chainid, uint256(50),  uint256(150), false);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(_bobWallet.addr);
			_channel.Update(sequence, address(_channel), block.chainid, 50, 150,  sigAlice, sigBob);
			assertChState(1, sequence, 50, 150);

			vm.expectRevert("Sequence number invalid. Too low.");
			vm.prank(_bobWallet.addr);
			_channel.Update(sequence, address(_channel), block.chainid, 50, 150,  sigAlice, sigBob);
			assertChState(1, sequence, 50, 150);
		}

		// Wrong address
		{
			vm.expectRevert("Wrong contract address.");
			address charlie = vm.createWallet("charlie").addr;
			bytes memory m = abi.encodePacked(sequence + 1, charlie, block.chainid, uint256(50),  uint256(150), false);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, abi.encodePacked(false));

			vm.prank(_bobWallet.addr);
			_channel.Update(sequence + 1, charlie, block.chainid, 50, 150,  sigAlice, sigBob);
			assertChState(1, sequence, 50, 150);
		}

		unilateralClose(_aliceWallet);

		// Pay after channel closure
		{
			vm.expectRevert("Channel must be open.");
			pay(_aliceWallet, 1, 0, 0);
		}
	}

	function test_deposit() public {
		bytes memory m = abi.encodePacked(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), false);
		bytes memory sigAlice = sign(_aliceWallet, m);
		bytes memory sigBob = sign(_bobWallet, m);
		bytes memory sigCharlie = sign(_charlieWallet, m);

        // Deposit before channel open
		{
			vm.expectRevert("Channel must be open.");
            _channel.deposit{value : 1}(1, address(_channel), block.chainid, 1, 0, sigAlice, sigBob);			
		}

		init(600);

		
		vm.deal(_aliceWallet.addr, 10);
		vm.deal(_bobWallet.addr, 10);

		assertEq(_channel.GetState(), 1);
		assertEq(_channel.GetCoinsAlice(), 0);
        assertEq(_channel.GetCoinsBob(), 0);
        assertEq(_channel.GetSequence(), 0);	

		// No coins deposited Alice
		vm.prank(_aliceWallet.addr);
		vm.expectRevert("Insufficient amount deposited.");
		_channel.deposit{value : 0}(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), sigAlice, sigBob);

		// No coins deposited Bob
		vm.prank(_bobWallet.addr);
		vm.expectRevert("Insufficient amount deposited.");
		_channel.deposit{value : 0}(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), sigAlice, sigBob);

		// Message by non-participant
		vm.expectRevert("Sender is not channel participant.");
		_channel.deposit{value : 1}(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), sigAlice, sigBob);

		// Invalid signature from Alice
		vm.expectRevert("Invalid Signature from Alice.");
		vm.prank(_aliceWallet.addr);
		_channel.deposit{value : 1}(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), sigCharlie, sigBob);

		vm.expectRevert("Invalid Signature from Alice.");
		vm.prank(_bobWallet.addr);
		_channel.deposit{value : 1}(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), sigCharlie, sigBob);

		// Invalid signature from Bob
		vm.expectRevert("Invalid Signature from Bob.");
		vm.prank(_aliceWallet.addr);
		_channel.deposit{value : 1}(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), sigAlice, sigCharlie);

		vm.expectRevert("Invalid Signature from Bob.");
		vm.prank(_bobWallet.addr);
		_channel.deposit{value : 1}(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), sigAlice, sigCharlie);

		// Successful deposit from Alice
		vm.prank(_aliceWallet.addr);
		_channel.deposit{value : 1}(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), sigAlice, sigBob);

		assertEq(_channel.GetState(), 1);
		assertEq(_channel.GetCoinsAlice(), 1);
        assertEq(_channel.GetCoinsBob(), 0);
        assertEq(_channel.GetSequence(), 1);	
		
		bytes memory m3 = abi.encodePacked(uint256(2), address(_channel), block.chainid, uint256(1), uint256(2), false);
		bytes memory sig3Alice = sign(_aliceWallet, m3);
		bytes memory sig3Bob = sign(_bobWallet, m3);

		// Insufficient Channel funds
		vm.prank(_bobWallet.addr);
		vm.expectRevert("Balances do not match coins in contract.");
		_channel.deposit{value : 1}(uint256(2), address(_channel), block.chainid, uint256(1), uint256(2), sig3Alice, sig3Bob);

		// Successful deposit from Bob
		vm.prank(_bobWallet.addr);
		_channel.deposit{value : 2}(uint256(2), address(_channel), block.chainid, uint256(1), uint256(2), sig3Alice, sig3Bob);
		assertEq(_channel.GetState(), 1);
		assertEq(_channel.GetCoinsAlice(), 1);
        assertEq(_channel.GetCoinsBob(), 2);
        assertEq(_channel.GetSequence(), 2);

		// Replay attack
		vm.expectRevert("Sequence number invalid. Too low.");
		vm.prank(_bobWallet.addr);
		_channel.deposit{value : 2}(uint256(2), address(_channel), block.chainid, uint256(1), uint256(2), sig3Alice, sig3Bob);

		// Submit old state
		vm.expectRevert("Sequence number invalid. Too low.");
		vm.prank(_aliceWallet.addr);
		_channel.deposit{value : 1}(uint256(1), address(_channel), block.chainid, uint256(1), uint256(0), sigAlice, sigBob);

		// Submit with low sequence number	
		{
		    bytes memory m4 = abi.encodePacked(uint256(1), address(_channel), block.chainid, uint256(2), uint256(2), false);
		    bytes memory sig4Alice = sign(_aliceWallet, m4);
		    bytes memory sig4Bob = sign(_bobWallet, m4);

            vm.expectRevert("Sequence number invalid. Too low.");
		    vm.prank(_aliceWallet.addr);
		    _channel.deposit{value : 1}(uint256(2), address(_channel), block.chainid, uint256(2), uint256(2), sig4Alice, sig4Bob);
		}	


		// Submit to wrong contract
		{
		    bytes memory m5 = abi.encodePacked(uint256(3), _charlieWallet.addr, block.chainid, uint256(2), uint256(2), false);
		    bytes memory sig5Alice = sign(_aliceWallet, m5);
		    bytes memory sig5Bob = sign(_bobWallet, m5);

            vm.expectRevert("Wrong contract address.");
		    vm.prank(_aliceWallet.addr);
		    _channel.deposit{value : 1}(uint256(3), _charlieWallet.addr, block.chainid, uint256(2), uint256(2), sig5Alice, sig5Bob);
		}

		unilateralClose(_aliceWallet);

		// Deposit after channel close
		{
			vm.expectRevert("Channel must be open.");
            _channel.deposit{value : 1}(1, address(_channel), block.chainid, 1, 0, sigAlice, sigBob);			
		}
	}

}