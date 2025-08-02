// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.6.6;

// Uncomment this line to use console.log
// import "hardhat/console.sol";

// Uniswap interface and library imports
import "./interfaces/IUniswapV2Factory.sol";
import "./interfaces/IUniswapV2Pair.sol";
import "./interfaces/IUniswapV2Router01.sol";
import "./interfaces/IUniswapV2Router02.sol";
import "./interfaces/IERC20.sol";
import "./libraries/UniswapV2Library.sol";
import "./libraries/SafeERC20.sol";
import "hardhat/console.sol";

contract FlashLoan {
     using SafeERC20 for IERC20;
    // Factory and Routing Addresses
    address private constant PANCAKE_FACTORY =
        0xcA143Ce32Fe78f1f7019d7d551a6402fC5350c73;
    address private constant PANCAKE_ROUTER =
        0x10ED43C718714eb63d5aA57B78B54704E256024E;

    // Token Addresses
    address private constant BUSD = 0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56;
    address private constant WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
    address private constant CROX = 0x2c094F5A7D1146BB93850f629501eB749f6Ed491;
    address private constant CAKE = 0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82;

    uint256 private deadline = block.timestamp + 1 days;
    uint256 private constant MAX_INT =
        115792089237316195423570985008687907853269984665640564039457584007913129639935;

        // The name for _busdBorrow could have been _tokenBorrow, but just for simplicity it is what it is
        function initialArbitrage(address _busdBorrow, uint amount) public {
            // Give access to PANCAKE_ROUTER to use as many tokens as needed
            IERC20(BUSD).safeApprove(address(PANCAKE_ROUTER), MAX_INT);
            IERC20(CROX).safeApprove(address(PANCAKE_ROUTER), MAX_INT);
            IERC20(CAKE).safeApprove(address(PANCAKE_ROUTER), MAX_INT);

            // Find the liquidity pool that will help me trade between these two tokens
            address pair = IUniswapV2Factory(PANCAKE_FACTORY).getPair(_busdBorrow, WBNB);

            // If address does not exist, quit
            require(pair != address(0), "Pool does not exist");

            // Fetch the address for the 2 tokens for which we just found the liquitiy pool
            address token0 = IUniswapV2Pair(pair).token0();
            address token1 = IUniswapV2Pair(pair).token1();

            // If the address is of BUSD, then add amount to it, otherwise keep it 0
            uint amount0Out = token0 == _busdBorrow  ? amount : 0;
            uint amount1Out = token1 == _busdBorrow ? amount : 0;

            // This is needed to tell the below function that we plan to use the BUSD
            bytes memory data = abi.encode(_busdBorrow, amount, msg.sender);

            // Transfer the non-zero borrowed amount to 'this' smart contract in the 'data' variable
            IUniswapV2Pair(pair).swap(amount0Out, amount1Out, address(this), data);
        }

        // Now we have the BUSD, and we want to use it for triangular arbitrage
        function pancakeCall(address _sender, uint _amount0, uint _amount1, bytes calldata _data) external {
            // Fetch the two tokens again, this time the msg.sender should have the pair address
            address token0 = IUniswapV2Pair(msg.sender).token0();
            address token1 = IUniswapV2Pair(msg.sender).token1();

            // Find the liquidity pool again, for added security
            address pair = IUniswapV2Factory(PANCAKE_FACTORY).getPair(token0, token1);
            require(msg.sender == pair, "Pair does not match");

            // Send should have the address of the contract
            require(_sender == address(this), "Sender does not match");

            // Getting back what we encoded before
            (address busdBorrow, uint amount, address myAccount) = abi.decode(_data, (address, uint, address));

            // Fee calculation
            uint fee = ((amount * 3) / 997) + 1;
            uint repayAmount = amount + fee;
            uint loanAmount = _amount0 > 0 ? _amount0 : _amount1;

            // Triangular Arbitrage
            uint trade1Coin = placeTrade(BUSD, CROX, loanAmount);
            uint trade2Coin = placeTrade(CROX, CAKE, trade1Coin);
            uint trade3Coin = placeTrade(CAKE, BUSD, trade2Coin);

            // If we could not make profit, the whole trade will be reverted back
            bool result = checkResult(repayAmount, trade3Coin);
            require(result, "Arbitrage is not profitable");

            // If there was a profit, do the repayment of the loan and keep the profit
            IERC20(BUSD).transfer(myAccount, trade3Coin - repayAmount);
            IERC20(busdBorrow).transfer(pair, repayAmount);
        }

        // Simply return true if there was a profit
        function checkResult(uint _repayAmount, uint _acquiredCoin) private pure returns(bool) {
            return _acquiredCoin > _repayAmount;
        }

        function placeTrade(address _fromToken, address _toToken, uint _amountIn) private returns(uint) {
            // Get pair and make sure it exists
            address pair = IUniswapV2Factory(PANCAKE_FACTORY).getPair(_fromToken, _toToken);
            require(pair != address(0), "Pool does not exist");

            // Create an empty array of size 2
            address[] memory path = new address[](2);
            path[0] = _fromToken;
            path[1] = _toToken;

            // Estimates how much amount of toToken we will get by swapping our fromToken
            uint amountRequired = IUniswapV2Router01(PANCAKE_FACTORY).getAmountsOut(_amountIn, path)[1];

            // The exact amount that we will receive
            uint amountReceived = IUniswapV2Router01(PANCAKE_ROUTER).swapExactTokensForTokens(_amountIn, amountRequired, path, address(this), deadline)[1];

            require(amountReceived > 0, "Transaction aborted");

            return amountReceived;
        }
}
