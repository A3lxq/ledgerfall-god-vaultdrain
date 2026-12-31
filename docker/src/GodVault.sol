// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/// @title GovToken
contract GovToken {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    uint256 public totalSupply;

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
        totalSupply += amount;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        require(balanceOf[msg.sender] >= amount, "insufficient");
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        return true;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        require(balanceOf[from] >= amount, "insufficient");
        require(allowance[from][msg.sender] >= amount, "not allowed");
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        allowance[from][msg.sender] -= amount;
        return true;
    }
}

/// @title GodAMM
/// @notice Same bare constant-product pool as Ledgerfall Case 6 -- a
/// manipulable spot price with no TWAP.
contract GodAMM {
    GovToken public token;
    uint256 public reserveETH;
    uint256 public reserveToken;

    event Swap(address indexed who, uint256 ethIn, uint256 tokenIn, uint256 ethOut, uint256 tokenOut);

    constructor(GovToken _token) {
        token = _token;
    }

    function seed(uint256 tokenAmount) external payable {
        require(reserveETH == 0 && reserveToken == 0, "already seeded");
        require(token.transferFrom(msg.sender, address(this), tokenAmount), "transferFrom failed");
        reserveETH = msg.value;
        reserveToken = tokenAmount;
    }

    function swapETHForToken() external payable returns (uint256 outAmt) {
        uint256 k = reserveETH * reserveToken;
        uint256 newReserveETH = reserveETH + msg.value;
        uint256 newReserveToken = k / newReserveETH;
        outAmt = reserveToken - newReserveToken;
        reserveETH = newReserveETH;
        reserveToken = newReserveToken;
        require(token.transfer(msg.sender, outAmt), "transfer failed");
        emit Swap(msg.sender, msg.value, 0, 0, outAmt);
    }

    function swapTokenForETH(uint256 amountIn) external returns (uint256 outAmt) {
        require(token.transferFrom(msg.sender, address(this), amountIn), "transferFrom failed");
        uint256 k = reserveETH * reserveToken;
        uint256 newReserveToken = reserveToken + amountIn;
        uint256 newReserveETH = k / newReserveToken;
        outAmt = reserveETH - newReserveETH;
        reserveETH = newReserveETH;
        reserveToken = newReserveToken;
        (bool ok, ) = msg.sender.call{value: outAmt}("");
        require(ok, "eth transfer failed");
        emit Swap(msg.sender, 0, amountIn, outAmt, 0);
    }

    function getPrice() external view returns (uint256) {
        return (reserveETH * 1e18) / reserveToken;
    }
}

/// @title GodVault
/// @notice Ledgerfall Labs' capstone product: a rewards vault that sizes
/// each payout from GodAMM's manipulable spot price (Case 6's bug) AND
/// pays that reward out via a raw call before updating any bookkeeping
/// (Case 3's bug) -- in the same function. Inflate the price, then let one
/// call re-enter itself for as long as the vault still has real ETH.
contract GodVault {
    GovToken public token;
    GodAMM public amm;
    mapping(address => uint256) public claimedTotal;

    constructor(GovToken _token, GodAMM _amm) payable {
        token = _token;
        amm = _amm;
    }

    function claimReward() external {
        uint256 price = amm.getPrice();
        uint256 entitlement = (token.balanceOf(msg.sender) * price) / 1e18 / 100;
        require(entitlement > claimedTotal[msg.sender], "nothing to claim");
        uint256 reward = entitlement - claimedTotal[msg.sender];
        require(reward <= address(this).balance, "vault depleted");
        (bool ok, ) = msg.sender.call{value: reward}("");
        require(ok, "payout failed");
        claimedTotal[msg.sender] += reward;
    }

    function isSolved() external view returns (bool) {
        return address(this).balance <= 0.001 ether;
    }
}
