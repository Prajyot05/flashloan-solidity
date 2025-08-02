import { expect } from "chai";
import { ethers } from "hardhat";
import { fundContract } from "../utils/utitiles";
import { FlashLoan, IERC20 } from "../typechain-types";
import { BigNumberish } from "ethers";

describe("FlashLoan Contract", () => {
  let FLASHLOAN: FlashLoan;
  let busdInstance: IERC20;
  let BORROW_AMOUNT: BigNumberish;
  let FUND_AMOUNT: BigNumberish;
  let initialFundingHuman: string;

  const DECIMALS = 18;

  const BUSD_WHALE = "0xf977814e90da44bfa03b6295a0616a897441acec";
  const BUSD = "0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56";
  const CAKE = "0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82";
  const CROX = "0x2c094F5A7D1146BB93850f629501eB749f6Ed491";

  beforeEach(async () => {
    // Check whale's native balance
    const whale_balance = await ethers.provider.getBalance(BUSD_WHALE);
    expect(whale_balance).not.equal(0);

    // Get a typed instance of the BUSD contract
    busdInstance = await ethers.getContractAt("IERC20", BUSD);

    // Deploy Smart Contract
    const FlashLoanFactory = await ethers.getContractFactory("FlashLoan");
    FLASHLOAN = await FlashLoanFactory.deploy();
    await FLASHLOAN.waitForDeployment();

    const borrowAmountHuman = "1";
    BORROW_AMOUNT = ethers.parseUnits(borrowAmountHuman, DECIMALS);

    const initialFundingHuman = "1";
    FUND_AMOUNT = ethers.parseUnits(initialFundingHuman, DECIMALS);

    await fundContract(
      busdInstance,
      BUSD_WHALE,
      await (await FLASHLOAN).getAddress(),
      initialFundingHuman
    );
  });
  describe("Arbitrage Execution", () => {
    it("Ensures the contract is funded", async () => {
      // FLASHLOAN is our smart contract, we are checking its BUSD balance
      const flashLoanBalance = await FLASHLOAN.getBalanceOfToken(BUSD);
      const flashLoanBalanceHuman = ethers.formatUnits(
        flashLoanBalance,
        DECIMALS
      );
      expect(Number(flashLoanBalance)).equal(Number(initialFundingHuman));
    });
  });
});
