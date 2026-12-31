pragma solidity >=0.8.2 <0.10.0;

import {Test} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {PaymentChannel} from "../../src/PaymentChannel/PaymentChannel.sol";
import {PaymentChannelTest} from "./PaymentChannelTest.sol";

contract PaymentChannelSymbolicTest is PaymentChannelTest {

    function check_DisputeTime(uint256 contestationPeriod) public 
    {
        bool pass = false;
        uint256 minPeriod = 300;
        uint256 maxPeriod = 300 * 24 * 365;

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

        assertEq(pass, contestationPeriod >= minPeriod && contestationPeriod <= maxPeriod);
    }

}