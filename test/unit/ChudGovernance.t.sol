// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {ChudToken} from "../../src/governance/ChudToken.sol";
import {ChudGovernor} from "../../src/governance/ChudGovernor.sol";
import {ChudTimelock} from "../../src/governance/ChudTimelock.sol";
import {IGovernor} from "@openzeppelin/contracts/governance/IGovernor.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

contract ChudGovernanceTest is Test {
    ChudToken token;
    ChudGovernor governor;
    ChudTimelock timelock;

    address deployer = makeAddr("deployer");
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    uint256 constant PROPOSAL_THRESHOLD = 1_000_000e18;
    uint256 constant QUORUM = 4_000_000e18; // 4% of 100M

    function setUp() public {
        vm.startPrank(deployer);

        // Deploy token
        token = new ChudToken();

        // Deploy timelock with empty proposers/executors initially
        address[] memory proposers = new address[](0);
        address[] memory executors = new address[](1);
        executors[0] = address(0); // Anyone can execute

        timelock = new ChudTimelock(proposers, executors, deployer);

        // Deploy governor
        governor = new ChudGovernor(token, timelock);

        // Grant roles to governor
        timelock.grantRole(timelock.PROPOSER_ROLE(), address(governor));
        timelock.grantRole(timelock.CANCELLER_ROLE(), address(governor));

        // Distribute tokens for testing
        token.transfer(alice, 10_000_000e18); // 10M tokens (10%)
        token.transfer(bob, 5_000_000e18); // 5M tokens (5%)

        vm.stopPrank();

        // Users delegate to themselves to activate voting power
        vm.prank(alice);
        token.delegate(alice);

        vm.prank(bob);
        token.delegate(bob);

        vm.prank(deployer);
        token.delegate(deployer);

        // Advance block so checkpoints are recorded
        // ERC20Votes uses past block snapshots, so we need at least 1 block after delegation
        vm.roll(block.number + 1);
    }

    // ============ TOKEN TESTS ============

    function test_TokenInitialState() public view {
        assertEq(token.name(), "Chud");
        assertEq(token.symbol(), "CHUD");
        assertEq(token.totalSupply(), 100_000_000e18);
        assertEq(token.MAX_SUPPLY(), 100_000_000e18);
    }

    function test_TokenDelegation() public view {
        // After delegation, voting power should equal balance
        assertEq(token.getVotes(alice), 10_000_000e18);
        assertEq(token.getVotes(bob), 5_000_000e18);
    }

    function test_TokenDelegationTransfer() public {
        uint256 aliceVotesBefore = token.getVotes(alice);

        // Alice transfers to bob
        vm.prank(alice);
        token.transfer(bob, 1_000_000e18);

        // Voting power should update
        assertEq(token.getVotes(alice), aliceVotesBefore - 1_000_000e18);
        assertEq(token.getVotes(bob), 5_000_000e18 + 1_000_000e18);
    }

    // ============ GOVERNOR TESTS ============

    function test_GovernorSettings() public view {
        assertEq(governor.name(), "Chud Governor");
        assertEq(governor.votingDelay(), 7200); // 1 day
        assertEq(governor.votingPeriod(), 21600); // 3 days
        assertEq(governor.proposalThreshold(), PROPOSAL_THRESHOLD);
    }

    function test_CreateProposal() public {
        // Alice has 10M tokens, above threshold
        address[] memory targets = new address[](1);
        targets[0] = address(token);

        uint256[] memory values = new uint256[](1);
        values[0] = 0;

        bytes[] memory calldatas = new bytes[](1);
        calldatas[0] = abi.encodeWithSignature("transfer(address,uint256)", bob, 1000e18);

        string memory description = "Transfer tokens to Bob";

        vm.prank(alice);
        uint256 proposalId = governor.propose(targets, values, calldatas, description);

        assertGt(proposalId, 0);
        assertEq(uint256(governor.state(proposalId)), uint256(IGovernor.ProposalState.Pending));
    }

    function test_CreateProposalRevertsBelowThreshold() public {
        // Bob has 5M tokens, below 1M threshold... wait, that's above.
        // Let's create a user with fewer tokens
        address lowHolder = makeAddr("lowHolder");
        vm.prank(deployer);
        token.transfer(lowHolder, 100_000e18); // Only 100k tokens

        vm.prank(lowHolder);
        token.delegate(lowHolder);

        address[] memory targets = new address[](1);
        targets[0] = address(token);

        uint256[] memory values = new uint256[](1);
        bytes[] memory calldatas = new bytes[](1);
        calldatas[0] = "";

        vm.prank(lowHolder);
        vm.expectRevert();
        governor.propose(targets, values, calldatas, "Should fail");
    }

    function test_VoteOnProposal() public {
        // Create proposal
        (uint256 proposalId, , , , ) = _createProposal();

        // Move past voting delay
        vm.roll(block.number + 7201);

        assertEq(uint256(governor.state(proposalId)), uint256(IGovernor.ProposalState.Active));

        // Alice votes for
        vm.prank(alice);
        governor.castVote(proposalId, 1); // 1 = For

        // Bob votes against
        vm.prank(bob);
        governor.castVote(proposalId, 0); // 0 = Against

        // Check votes
        (uint256 againstVotes, uint256 forVotes, uint256 abstainVotes) = governor.proposalVotes(
            proposalId
        );

        assertEq(forVotes, 10_000_000e18); // Alice's votes
        assertEq(againstVotes, 5_000_000e18); // Bob's votes
        assertEq(abstainVotes, 0);
    }

    function test_ProposalSucceeds() public {
        (uint256 proposalId, , , , ) = _createProposal();

        // Move past voting delay
        vm.roll(block.number + 7201);

        // Alice and deployer vote for (10M + 85M = 95M, well above quorum)
        vm.prank(alice);
        governor.castVote(proposalId, 1);

        vm.prank(deployer);
        governor.castVote(proposalId, 1);

        // Move past voting period
        vm.roll(block.number + 21601);

        assertEq(uint256(governor.state(proposalId)), uint256(IGovernor.ProposalState.Succeeded));
    }

    function test_ProposalDefeated() public {
        (uint256 proposalId, , , , ) = _createProposal();

        // Move past voting delay
        vm.roll(block.number + 7201);

        // Only bob votes against (5M), alice and deployer don't vote
        // No quorum reached
        vm.prank(bob);
        governor.castVote(proposalId, 0);

        // Move past voting period
        vm.roll(block.number + 21601);

        assertEq(uint256(governor.state(proposalId)), uint256(IGovernor.ProposalState.Defeated));
    }

    function test_QueueAndExecuteProposal() public {
        // Create a proposal that sends ETH to bob
        address[] memory targets = new address[](1);
        targets[0] = bob;

        uint256[] memory values = new uint256[](1);
        values[0] = 1 ether;

        bytes[] memory calldatas = new bytes[](1);
        calldatas[0] = "";

        string memory description = "Send 1 ETH to Bob";

        // Fund the timelock
        vm.deal(address(timelock), 10 ether);

        vm.prank(alice);
        uint256 proposalId = governor.propose(targets, values, calldatas, description);

        // Move past voting delay
        vm.roll(block.number + 7201);

        // Vote for
        vm.prank(alice);
        governor.castVote(proposalId, 1);

        vm.prank(deployer);
        governor.castVote(proposalId, 1);

        // Move past voting period
        vm.roll(block.number + 21601);

        // Queue
        bytes32 descriptionHash = keccak256(bytes(description));
        governor.queue(targets, values, calldatas, descriptionHash);

        assertEq(uint256(governor.state(proposalId)), uint256(IGovernor.ProposalState.Queued));

        // Move past timelock delay (2 days)
        vm.warp(block.timestamp + 2 days + 1);

        // Execute
        uint256 bobBalanceBefore = bob.balance;
        governor.execute(targets, values, calldatas, descriptionHash);

        assertEq(uint256(governor.state(proposalId)), uint256(IGovernor.ProposalState.Executed));
        assertEq(bob.balance, bobBalanceBefore + 1 ether);
    }

    // ============ TIMELOCK TESTS ============

    function test_TimelockDelay() public view {
        assertEq(timelock.getMinDelay(), 2 days);
    }

    function test_TimelockRoles() public view {
        // Governor should have proposer role
        assertTrue(timelock.hasRole(timelock.PROPOSER_ROLE(), address(governor)));
        // Anyone can execute (address(0) has executor role)
        assertTrue(timelock.hasRole(timelock.EXECUTOR_ROLE(), address(0)));
    }

    // ============ HELPERS ============

    function _createProposal()
        internal
        returns (
            uint256 proposalId,
            address[] memory targets,
            uint256[] memory values,
            bytes[] memory calldatas,
            string memory description
        )
    {
        targets = new address[](1);
        targets[0] = address(token);

        values = new uint256[](1);
        values[0] = 0;

        calldatas = new bytes[](1);
        calldatas[0] = abi.encodeWithSignature("transfer(address,uint256)", bob, 1000e18);

        description = "Transfer tokens to Bob";

        vm.prank(alice);
        proposalId = governor.propose(targets, values, calldatas, description);
    }
}
