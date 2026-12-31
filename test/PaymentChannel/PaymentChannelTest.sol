pragma solidity >=0.8.2 <0.10.0;

import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";

abstract contract PaymentChannelTest is Test {
    PaymentChannel _channel;
	
	Vm.Wallet public _aliceWallet;
	Vm.Wallet public _bobWallet;
    Vm.Wallet _charlieWallet;

    function setUp() public virtual {
        _aliceWallet = vm.createWallet("alice");
	    _bobWallet = vm.createWallet("bob");
        _charlieWallet = vm.createWallet("charlie");

        _channel = new PaymentChannel(_aliceWallet.addr, _bobWallet.addr);
    }

	// Helper functions
    /// builds a prefixed hash to mimic the behavior of eth_sign. https://docs.soliditylang.org/en/v0.8.7/solidity-by-example.html#creating-and-verifying-signatures
    function prefixed(bytes32 hash) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", hash));
    }

    function init(uint256 contestationPeriod) public
	{
        bytes memory sig_alice = sign(_aliceWallet, abi.encodePacked(_aliceWallet.addr, _bobWallet.addr, address(_channel), block.chainid, contestationPeriod));		
        bytes memory sig_bob = sign(_bobWallet, abi.encodePacked(_aliceWallet.addr, _bobWallet.addr, address(_channel), block.chainid, contestationPeriod));
		
	    _channel.init(address(_channel), contestationPeriod, sig_alice, sig_bob);
	}

    function sign(Vm.Wallet memory wallet, bytes memory data) internal pure returns (bytes memory) {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(wallet.privateKey, prefixed(keccak256(data)));
		return abi.encodePacked(r, s, v);
    }

    function deposit(Vm.Wallet memory payer, uint256 sequence, uint256 coins) public {
        uint256 cAlice = _channel.GetCoinsAlice();
        uint256 cBob = _channel.GetCoinsBob();

        if (payer.addr == _aliceWallet.addr) {
            vm.deal(_aliceWallet.addr, coins);
            cAlice += coins;
            vm.prank(_aliceWallet.addr);
        } else if (payer.addr == _bobWallet.addr) {
            vm.deal(_bobWallet.addr, coins);
            cBob += coins;
            vm.prank(_bobWallet.addr);
        } else {
            assert(false);
        }

        bytes memory m = abi.encodePacked(sequence, address(_channel), block.chainid, cAlice, cBob, false);
		bytes memory sigAlice = sign(_aliceWallet, m);
		bytes memory sigBob = sign(_bobWallet, m);

        _channel.deposit{value : coins}(sequence, address(_channel), block.chainid, cAlice, cBob, sigAlice, sigBob);
    }

    function pay(Vm.Wallet memory sender, uint256 sequence, uint256 aliceCoins, uint256 bobCoins) public {
			bytes memory m = abi.encodePacked(sequence, address(_channel), block.chainid, aliceCoins, bobCoins, false);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(sender.addr);
			_channel.Update(sequence, address(_channel), block.chainid, aliceCoins, bobCoins, sigAlice, sigBob);
	}

    function bilateralClose(Vm.Wallet memory sender, uint256 sequence, uint256 aliceCoins, uint256 bobCoins) public {
			bytes memory m = abi.encodePacked(sequence, address(_channel), block.chainid, aliceCoins, bobCoins, true);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(sender.addr);
			_channel.BilateralClose(sequence, address(_channel), block.chainid, aliceCoins, bobCoins, sigAlice, sigBob);
	}

    function unilateralClose(Vm.Wallet memory sender) public {
			vm.prank(sender.addr);
			_channel.UnilateralClose();
	}

    function contest(Vm.Wallet memory sender, uint256 sequence, uint256 aliceCoins, uint256 bobCoins) public {
			bytes memory m = abi.encodePacked(sequence, address(_channel), block.chainid, aliceCoins, bobCoins, false);
		    bytes memory sigAlice = sign(_aliceWallet, m);
		    bytes memory sigBob = sign(_bobWallet, m);

			vm.prank(sender.addr);
			_channel.contestClose(sequence, address(_channel), block.chainid, aliceCoins, bobCoins, sigAlice, sigBob);
	}

    function unilateralPayout(Vm.Wallet memory sender) public
    {
        vm.prank(sender.addr);
        _channel.expiredClose();
    }

    function assertChState(uint256 state, uint256 sequence, uint256 aliceCoins, uint256 bobCoins) public view
    {
        assertEq(_channel.GetState(), state);
		assertEq(_channel.GetCoinsAlice(), aliceCoins);
        assertEq(_channel.GetCoinsBob(), bobCoins);
        assertEq(_channel.GetSequence(), sequence);
    }

}