// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

import "forge-std/Test.sol";
import "forge-std/console.sol";
import "../src/Multisig.sol";


contract MultisigDirectTest is Test {

    Multisig public multisig;

    address public owner     = makeAddr("owner");
    address public alice     = makeAddr("alice");
    address public bob       = makeAddr("bob");
    address public charlie   = makeAddr("charlie");
    address public recipient = makeAddr("recipient");
    address public stranger  = makeAddr("stranger");

    event succcessfullyAdded(uint256 indexed adminId, bool hasSigned);
    event successfullyRemoved(uint256 indexed adminId, uint256 timestamp);

    // ── Setup ─────────────────────────────────────────────────────────────────
    function setUp() public {
        vm.prank(owner);
        multisig = new Multisig(owner);
        vm.deal(address(multisig), 10 ether);
    }

    // ── Deployment ────────────────────────────────────────────────────────────

    function test_Deployment_OwnerIsSet() public view {
        assertEq(multisig.owner(), owner, "owner should be set on deployment");
    }

    function test_Deployment_WalletIsEmpty() public {
        vm.expectRevert();
        multisig.wallet(0);
    }

    function test_Deployment_BalanceIsZero() public {
        vm.prank(owner);
        Multisig freshWallet = new Multisig(owner);
        assertEq(address(freshWallet).balance, 0, "fresh wallet should have zero balance");
    }



    function test_Deposit_Success() public {
        vm.deal(alice, 5 ether);
        vm.prank(alice);
        multisig.deposit{value: 2 ether}();
        assertEq(address(multisig).balance, 12 ether, "balance should increase by deposit");
    }

    function test_Deposit_RevertOnZeroValue() public {
        vm.prank(alice);
        vm.expectRevert("please send some ether");
        multisig.deposit{value: 0}();
    }

    function test_Deposit_MultipleDepositors() public {
        vm.deal(alice, 2 ether);
        vm.deal(bob, 2 ether);
        vm.deal(charlie, 2 ether);

        vm.prank(alice);   multisig.deposit{value: 1 ether}();
        vm.prank(bob);     multisig.deposit{value: 1 ether}();
        vm.prank(charlie); multisig.deposit{value: 1 ether}();

        assertEq(address(multisig).balance, 13 ether, "all deposits should accumulate");
    }

    function test_Receive_Fallback_AcceptsEther() public {
        vm.deal(alice, 2 ether);
        vm.prank(alice);
        (bool success, ) = address(multisig).call{value: 1 ether}("");
        assertTrue(success, "receive fallback should accept ether");
        assertEq(address(multisig).balance, 11 ether);
    }


    function test_AddParticipant_Success() public {
        multisig.addParticipant(1, false);
        (uint256 id, bool signed) = multisig.wallet(0);
        assertEq(id, 1,     "adminId should be 1");
        assertFalse(signed, "hasSigned should be false");
    }

    function test_AddParticipant_EmitsEvent() public {
        vm.expectEmit(true, false, false, true);
        emit succcessfullyAdded(1, false);
        multisig.addParticipant(1, false);
    }

    function test_AddParticipant_RevertOnZeroId() public {
        vm.expectRevert("please enter the adminId you wish to enter");
        multisig.addParticipant(0, false);
    }

    function test_AddParticipant_RevertOnDuplicate() public {
        multisig.addParticipant(1, false);
        vm.expectRevert("the admin has already been added");
        multisig.addParticipant(1, false);
    }

    function test_AddParticipant_ThreeAdmins() public {
        multisig.addParticipant(1, false);
        multisig.addParticipant(2, false);
        multisig.addParticipant(3, false);

        (uint256 id1, ) = multisig.wallet(0);
        (uint256 id2, ) = multisig.wallet(1);
        (uint256 id3, ) = multisig.wallet(2);

        assertEq(id1, 1, "first admin should be id 1");
        assertEq(id2, 2, "second admin should be id 2");
        assertEq(id3, 3, "third admin should be id 3");
    }

    function test_AddParticipant_CanAddWithSignedTrue() public {
        multisig.addParticipant(1, true);
        (, bool signed) = multisig.wallet(0);
        assertTrue(signed, "admin added with hasSigned true should reflect that");
    }


    function test_RemoveParticipant_Success() public {
        multisig.addParticipant(1, false);
        multisig.addParticipant(2, false);
        multisig.addParticipant(3, false);
        multisig.removeParticipant(2);

        vm.expectRevert();
        multisig.wallet(2);
    }

    function test_RemoveParticipant_SwapAndPop() public {
        multisig.addParticipant(1, false);
        multisig.addParticipant(2, false);
        multisig.addParticipant(3, false);
        multisig.removeParticipant(1);
        assertEq(id, 3, "last admin should swap into removed position");
    }

    function test_RemoveParticipant_EmitsEvent() public {
        multisig.addParticipant(1, false);
        vm.expectEmit(true, false, false, false);
        emit successfullyRemoved(1, block.timestamp);
        multisig.removeParticipant(1);
    }

    function test_RemoveParticipant_RevertOnZeroId() public {
        vm.expectRevert("please enter the adminId you wish to remove");
        multisig.removeParticipant(0);
    }

    function test_RemoveParticipant_NonExistentId_NoRevert() public {
        multisig.addParticipant(1, false);
        multisig.removeParticipant(99);
        (uint256 id, ) = multisig.wallet(0);
        assertEq(id, 1, "original admin should still be there");
    }

    function test_RemoveParticipant_ThenReAdd() public {
        multisig.addParticipant(1, false);
        multisig.removeParticipant(1);
        multisig.addParticipant(1, false); 
        (uint256 id, ) = multisig.wallet(0);
        assertEq(id, 1, "admin should be re-added successfully");
    }


    function test_SignWallet_SignsFirstUnsigned() public {
        multisig.addParticipant(1, false);
        multisig.signWallet();
        (, bool signed) = multisig.wallet(0);
        assertTrue(signed, "first admin should now be signed");
    }

    function test_SignWallet_SignsInOrder() public {
        multisig.addParticipant(1, false);
        multisig.addParticipant(2, false);
        multisig.addParticipant(3, false);

        multisig.signWallet(); 
        multisig.signWallet(); 

        (, bool s1) = multisig.wallet(0);
        (, bool s2) = multisig.wallet(1);
        (, bool s3) = multisig.wallet(2);

        assertTrue(s1,  "admin 1 should be signed");
        assertTrue(s2,  "admin 2 should be signed");
        assertFalse(s3, "admin 3 should not be signed yet");
    }

    function test_SignWallet_RevertWhenAllSigned() public {
        multisig.addParticipant(1, true);
        multisig.addParticipant(2, true);
        vm.expectRevert("user has signed and hence can sign no further");
        multisig.signWallet();
    }

    function test_SignWallet_SkipsAlreadySigned() public {
        multisig.addParticipant(1, true);  
        multisig.addParticipant(2, false);
        multisig.signWallet();             
        (, bool s2) = multisig.wallet(1);
        assertTrue(s2, "admin 2 should now be signed");
    }


    function test_AccessWallet_Success() public {
        multisig.addParticipant(1, true);
        multisig.addParticipant(2, true);
        multisig.addParticipant(3, false);

        uint256 before = recipient.balance;
        multisig.accessWallet(1 ether, recipient);

        assertEq(recipient.balance, before + 1 ether,  "recipient should receive ether");
        assertEq(multisig.adminTokens(recipient), 1 ether, "adminTokens should record amount");
        assertEq(address(multisig).balance, 9 ether, "contract balance should decrease");
    }

    function test_AccessWallet_AccumulatesAdminTokens() public {
        multisig.addParticipant(1, true);
        multisig.addParticipant(2, true);

        multisig.accessWallet(1 ether, recipient);
        multisig.accessWallet(2 ether, recipient);
        multisig.accessWallet(3 ether, recipient);

        assertEq(multisig.adminTokens(recipient), 6 ether, "adminTokens should accumulate across calls");
    }

    function test_AccessWallet_RevertOnZeroAmount() public {
        multisig.addParticipant(1, true);
        multisig.addParticipant(2, true);
        vm.expectRevert("please enter an amount you will like to withdraw");
        multisig.accessWallet(0, recipient);
    }

    function test_AccessWallet_RevertOnInsufficientBalance() public {
        multisig.addParticipant(1, true);
        multisig.addParticipant(2, true);
        vm.expectRevert("insufficient contract balance");
        multisig.accessWallet(100 ether, recipient);
    }

    function test_AccessWallet_RevertOnlyOneSigner() public {
        multisig.addParticipant(1, true);
        multisig.addParticipant(2, false);
        vm.expectRevert("you are not allowed access until more than two admins have signed");
        multisig.accessWallet(1 ether, recipient);
    }

    function test_AccessWallet_RevertNoSigners() public {
        multisig.addParticipant(1, false);
        multisig.addParticipant(2, false);
        multisig.addParticipant(3, false);
        vm.expectRevert("you are not allowed access until more than two admins have signed");
        multisig.accessWallet(1 ether, recipient);
    }

    function test_AccessWallet_ExactlyTwoSigners_Passes() public {
        multisig.addParticipant(1, true);
        multisig.addParticipant(2, true);
        multisig.accessWallet(1 ether, recipient); 
        assertEq(recipient.balance, 1 ether);
    }


    function testFuzz_Deposit(uint256 _amount) public {
        vm.assume(_amount > 0 && _amount <= 100 ether);
        vm.deal(alice, _amount);
        vm.prank(alice);
        multisig.deposit{value: _amount}();
        assertEq(address(multisig).balance, 10 ether + _amount);
    }

    function testFuzz_AddParticipant(uint256 _adminId) public {
        vm.assume(_adminId > 0);
        multisig.addParticipant(_adminId, false);
        (uint256 id, ) = multisig.wallet(0);
        assertEq(id, _adminId);
    }

    function testFuzz_AccessWallet(uint256 _amount) public {
        vm.assume(_amount > 0 && _amount <= 10 ether);
        multisig.addParticipant(1, true);
        multisig.addParticipant(2, true);
        multisig.accessWallet(_amount, recipient);
        assertEq(multisig.adminTokens(recipient), _amount);
        assertEq(address(multisig).balance, 10 ether - _amount);
    }
}


contract MultisigFactoryTest is Test {

    MultisigFactory public factory;

    address public factoryDeployer = makeAddr("factoryDeployer");
    address public alice           = makeAddr("alice");
    address public bob             = makeAddr("bob");
    address public charlie         = makeAddr("charlie");
    address public recipient       = makeAddr("recipient");

    event WalletCreated(address indexed multisigAddress, address indexed owner, uint256 timestamp);

    function setUp() public {
        vm.prank(factoryDeployer);
        factory = new MultisigFactory();
    }


    function test_Factory_OwnerIsSet() public view {
        assertEq(factory.factoryOwner(), factoryDeployer, "factory owner should be deployer");
    }

    function test_Factory_StartsWithZeroWallets() public view {
        assertEq(factory.getTotalWallets(), 0, "factory should start with zero wallets");
    }


    function test_Factory_CreateWallet_ReturnsAddress() public {
        vm.prank(alice);
        address walletAddr = factory.createWallet();
        assertTrue(walletAddr != address(0), "wallet address should not be zero");
    }

    function test_Factory_CreateWallet_SetsCorrectOwner() public {
        vm.prank(alice);
        address walletAddr = factory.createWallet();
        Multisig wallet = Multisig(payable(walletAddr));
        assertEq(wallet.owner(), alice, "wallet owner should be alice");
    }

    function test_Factory_CreateWallet_EmitsEvent() public {
        vm.prank(alice);
        vm.expectEmit(false, true, false, false);
        emit WalletCreated(address(0), alice, block.timestamp);
        factory.createWallet();
    }

    function test_Factory_CreateWallet_IncrementsTotalWallets() public {
        vm.prank(alice);   factory.createWallet();
        vm.prank(bob);     factory.createWallet();
        vm.prank(charlie); factory.createWallet();
        assertEq(factory.getTotalWallets(), 3, "total wallets should be 3");
    }

    function test_Factory_CreateWallet_EachAddressIsUnique() public {
        vm.prank(alice);
        address wallet1 = factory.createWallet();
        vm.prank(alice);
        address wallet2 = factory.createWallet();
        assertTrue(wallet1 != wallet2, "each deployed wallet should have a unique address");
    }

    function test_Factory_CreateWallet_RecordsTimestamp() public {
        vm.warp(1000);
        vm.prank(alice);
        factory.createWallet();

        MultisigFactory.MultisigRecord[] memory records = factory.getAllWallets();
        assertEq(records[0].createdAt, 1000, "timestamp should match block.timestamp");
    }

    // ── GetMyWallets ──────────────────────────────────────────────────────────

    function test_Factory_GetMyWallets_ReturnsOwnWallets() public {
        vm.startPrank(alice);
        factory.createWallet();
        factory.createWallet();
        MultisigFactory.MultisigRecord[] memory aliceWallets = factory.getMyWallets();
        vm.stopPrank();
        assertEq(aliceWallets.length, 2, "alice should have 2 wallets");
    }

    function test_Factory_GetMyWallets_DoesNotReturnOthers() public {
        vm.prank(alice);   factory.createWallet();
        vm.prank(bob);     factory.createWallet();
        vm.prank(charlie); factory.createWallet();

        vm.prank(alice);
        MultisigFactory.MultisigRecord[] memory aliceWallets = factory.getMyWallets();
        assertEq(aliceWallets.length, 1, "alice should only see her own wallet");
    }

    function test_Factory_GetMyWallets_EmptyForNewUser() public {
        vm.prank(alice);
        MultisigFactory.MultisigRecord[] memory aliceWallets = factory.getMyWallets();
        assertEq(aliceWallets.length, 0, "new user should have zero wallets");
    }

    function test_Factory_GetMyWallets_OwnerAddressCorrect() public {
        vm.prank(alice);
        factory.createWallet();

        vm.prank(alice);
        MultisigFactory.MultisigRecord[] memory records = factory.getMyWallets();
        assertEq(records[0].owner, alice, "record owner should be alice");
    }


    function test_Factory_GetAllWallets_ReturnsAll() public {
        vm.prank(alice);   factory.createWallet();
        vm.prank(bob);     factory.createWallet();
        vm.prank(charlie); factory.createWallet();

        MultisigFactory.MultisigRecord[] memory all = factory.getAllWallets();
        assertEq(all.length, 3, "getAllWallets should return all 3 wallets");
    }

    function test_Factory_GetAllWallets_RecordsCorrectOwners() public {
        vm.prank(alice);   factory.createWallet();
        vm.prank(bob);     factory.createWallet();

        MultisigFactory.MultisigRecord[] memory all = factory.getAllWallets();
        assertEq(all[0].owner, alice, "first record should be alice");
        assertEq(all[1].owner, bob,   "second record should be bob");
    }


    function test_E2E_CreateAndUseWallet() public {
        vm.prank(alice);
        address walletAddr = factory.createWallet();
        Multisig wallet = Multisig(payable(walletAddr));

        vm.deal(walletAddr, 5 ether);

        wallet.addParticipant(1, true);
        wallet.addParticipant(2, true);
        wallet.addParticipant(3, false);

        uint256 before = recipient.balance;
        wallet.accessWallet(2 ether, recipient);

        assertEq(recipient.balance,      before + 2 ether, "recipient should receive 2 ether");
        assertEq(address(wallet).balance, 3 ether,         "wallet balance should decrease");
        assertEq(wallet.adminTokens(recipient), 2 ether,   "adminTokens should be recorded");
    }

    function test_E2E_MultipleUsersIndependentWallets() public {

        vm.prank(alice);
        address aliceWallet = factory.createWallet();

        vm.prank(bob);
        address bobWallet = factory.createWallet();

        vm.deal(aliceWallet, 5 ether);
        vm.deal(bobWallet,   5 ether);

        Multisig aWallet = Multisig(payable(aliceWallet));
        Multisig bWallet = Multisig(payable(bobWallet));

        aWallet.addParticipant(1, true);
        aWallet.addParticipant(2, true);
        aWallet.accessWallet(1 ether, recipient);

        assertEq(address(bWallet).balance, 5 ether, "bob wallet should be unaffected");
        assertEq(address(aWallet).balance, 4 ether, "alice wallet should have decreased");
    }

    function test_E2E_FactoryRecordsAllActivity() public {
        vm.prank(alice);   factory.createWallet();
        vm.prank(bob);     factory.createWallet();
        vm.prank(charlie); factory.createWallet();
        vm.prank(alice);   factory.createWallet(); // 

        assertEq(factory.getTotalWallets(), 4, "factory should track all 4 wallets");

        vm.prank(alice);
        MultisigFactory.MultisigRecord[] memory aliceWallets = factory.getMyWallets();
        assertEq(aliceWallets.length, 2, "alice should have 2 wallets tracked");
    }

    function testFuzz_Factory_MultipleWallets(uint8 _count) public {
        vm.assume(_count > 0 && _count <= 20);
        for (uint8 i = 0; i < _count; i++) {
            vm.prank(alice);
            factory.createWallet();
        }
        assertEq(factory.getTotalWallets(), _count, "total wallets should match count");
    }
}
