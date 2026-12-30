pragma solidity >=0.8.2 <0.10.0;

import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";

contract PaymentChannelSymbolicTest is Test {
    PaymentChannel _channel;
	
	Vm.Wallet _aliceWallet;
	Vm.Wallet _bobWallet;

    function setUp() public {
        _aliceWallet = vm.createWallet("alice");
	    _bobWallet = vm.createWallet("bob");

        _channel = new PaymentChannel(_aliceWallet.addr, _bobWallet.addr);
    }

    /// builds a prefixed hash to mimic the behavior of eth_sign. https://docs.soliditylang.org/en/v0.8.7/solidity-by-example.html#creating-and-verifying-signatures
    function prefixed(bytes32 hash) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", hash));
    }

    function init(uint256 contestationPeriod) public
	{
	    bytes32 hash = prefixed(keccak256(abi.encodePacked(_aliceWallet.addr, _bobWallet.addr, address(_channel), contestationPeriod)));
		(uint8 v_a, bytes32 r_a, bytes32 s_a) = vm.sign(_aliceWallet.privateKey, hash);
		bytes memory sig_alice = abi.encodePacked(r_a, s_a, v_a);
		
		(uint8 v_b, bytes32 r_b, bytes32 s_b) = vm.sign(_bobWallet.privateKey, hash);
		bytes memory sig_bob = abi.encodePacked(r_b, s_b, v_b);
		
	    _channel.init(address(_channel), contestationPeriod, sig_alice, sig_bob);
	}

    function check_DisputeTime(uint256 contestationPeriod) public 
    {
        bool pass = false;
        uint256 minPeriod = 300;

        assert(_channel.GetState() == 0);

        try this.init(contestationPeriod) {
            pass = true;
            assert(_channel.GetState() == 1);
        }
        catch {
            assert(_channel.GetState() == 0);
        }

        assertEq(_channel.GetCoinsAlice(), 0);
        assertEq(_channel.GetCoinsBob(), 0);
        assertEq(_channel.GetSequence(), 0);

        assertEq(pass, contestationPeriod >= minPeriod);
    }

}