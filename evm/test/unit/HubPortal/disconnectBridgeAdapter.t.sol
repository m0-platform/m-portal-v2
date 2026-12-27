// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.34;

import {
    IAccessControl
} from "../../../lib/common/lib/openzeppelin-contracts-upgradeable/lib/openzeppelin-contracts/contracts/access/IAccessControl.sol";

import { IPortal } from "../../../src/interfaces/IPortal.sol";
import { TypeConverter } from "../../../src/libraries/TypeConverter.sol";

import { HubPortalUnitTestBase } from "./HubPortalUnitTestBase.sol";

contract DisconnectBridgeAdapterUnitTest is HubPortalUnitTestBase {
    using TypeConverter for *;

    function test_disconnectBridgeAdapter_revertsIfCalledByNonPauser() external {
        address[3] memory callers = [admin, operator, user];

        for (uint256 i; i < callers.length; ++i) {
            vm.expectRevert(
                abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, callers[i], hubPortal.PAUSER_ROLE())
            );
            vm.prank(callers[i]);
            hubPortal.disconnectBridgeAdapter(SPOKE_CHAIN_ID, address(bridgeAdapter));
        }
    }

    function test_disconnectBridgeAdapter_revertsIfUnsupportedBridgeAdapter() external {
        address wrongAdapter = makeAddr("wrongAdapter");

        vm.expectRevert(abi.encodeWithSelector(IPortal.UnsupportedBridgeAdapter.selector, SPOKE_CHAIN_ID, wrongAdapter));
        vm.prank(pauser);
        hubPortal.disconnectBridgeAdapter(SPOKE_CHAIN_ID, wrongAdapter);
    }

    function test_disconnectBridgeAdapter() external {
        vm.expectEmit();
        emit IPortal.DefaultBridgeAdapterSet(SPOKE_CHAIN_ID, address(0));
        vm.expectEmit();
        emit IPortal.SupportedBridgeAdapterSet(SPOKE_CHAIN_ID, address(bridgeAdapter), false);

        vm.prank(pauser);
        hubPortal.disconnectBridgeAdapter(SPOKE_CHAIN_ID, address(bridgeAdapter));

        assertFalse(hubPortal.supportedBridgeAdapter(SPOKE_CHAIN_ID, address(bridgeAdapter)));
        assertEq(hubPortal.defaultBridgeAdapter(SPOKE_CHAIN_ID), address(0));

        // The other chain is unaffected
        assertTrue(hubPortal.supportedBridgeAdapter(SPOKE_CHAIN_ID_2, address(bridgeAdapter)));
        assertEq(hubPortal.defaultBridgeAdapter(SPOKE_CHAIN_ID_2), address(bridgeAdapter));
    }

    function test_disconnectBridgeAdapter_keepsOtherDefaultAdapter() external {
        address secondAdapter = makeAddr("secondAdapter");

        vm.prank(operator);
        hubPortal.setSupportedBridgeAdapter(SPOKE_CHAIN_ID, secondAdapter, true);

        vm.prank(pauser);
        hubPortal.disconnectBridgeAdapter(SPOKE_CHAIN_ID, secondAdapter);

        assertFalse(hubPortal.supportedBridgeAdapter(SPOKE_CHAIN_ID, secondAdapter));
        assertEq(hubPortal.defaultBridgeAdapter(SPOKE_CHAIN_ID), address(bridgeAdapter));
    }

    function test_disconnectBridgeAdapter_blocksReceiveAndSend() external {
        vm.prank(pauser);
        hubPortal.disconnectBridgeAdapter(SPOKE_CHAIN_ID, address(bridgeAdapter));

        bytes memory unsupported = abi.encodeWithSelector(IPortal.UnsupportedBridgeAdapter.selector, SPOKE_CHAIN_ID, address(bridgeAdapter));

        vm.expectRevert(unsupported);
        vm.prank(address(bridgeAdapter));
        hubPortal.receiveMessage(SPOKE_CHAIN_ID, "");

        vm.expectRevert(unsupported);
        vm.prank(user);
        hubPortal.sendMTokenIndex(SPOKE_CHAIN_ID, user.toBytes32(), address(bridgeAdapter), "");
    }

    function test_disconnectBridgeAdapter_onlyOperatorCanRestore() external {
        vm.prank(pauser);
        hubPortal.disconnectBridgeAdapter(SPOKE_CHAIN_ID, address(bridgeAdapter));

        bytes memory unauthorized =
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, pauser, hubPortal.OPERATOR_ROLE());

        vm.expectRevert(unauthorized);
        vm.prank(pauser);
        hubPortal.setSupportedBridgeAdapter(SPOKE_CHAIN_ID, address(bridgeAdapter), true);

        vm.expectRevert(unauthorized);
        vm.prank(pauser);
        hubPortal.setDefaultBridgeAdapter(SPOKE_CHAIN_ID, address(bridgeAdapter));

        vm.prank(operator);
        hubPortal.setDefaultBridgeAdapter(SPOKE_CHAIN_ID, address(bridgeAdapter));

        assertTrue(hubPortal.supportedBridgeAdapter(SPOKE_CHAIN_ID, address(bridgeAdapter)));
    }
}
