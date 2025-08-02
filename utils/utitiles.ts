import { network, ethers } from "hardhat";
import { IERC20 } from "../typechain-types";

/**
 * @notice Transfers a specified amount of an ERC20 token from a sender to a recipient.
 * @param contract The ERC20 token contract instance.
 * @param sender The address of the account to send tokens from (the "whale").
 * @param recipient The address of the account to receive the tokens.
 * @param amount The amount of tokens to send (as a string, e.g., "100").
 */
const fundToken = async (
  contract: IERC20,
  sender: string,
  recipient: string,
  amount: string
): Promise<void> => {
  const FUND_AMOUNT = ethers.parseUnits(amount, 18);

  // Get the signer for the sender account
  const whale = await ethers.getSigner(sender);

  // Connect the whale signer to the contract and transfer tokens
  const contractSigner = contract.connect(whale);
  await contractSigner.transfer(recipient, FUND_AMOUNT);
};

/**
 * @notice Impersonates an account to fund a contract with ERC20 tokens.
 * @param contract The ERC20 token contract instance.
 * @param sender The address of the account to impersonate.
 * @param recipient The address of the contract or EOA to fund.
 * @param amount The amount of tokens to send (as a string).
 */
const fundContract = async (
  contract: IERC20,
  sender: string,
  recipient: string,
  amount: string
): Promise<void> => {
  // Impersonate the sender's account
  await network.provider.request({
    method: "hardhat_impersonateAccount",
    params: [sender],
  });

  // Fund the recipient with the specified token
  await fundToken(contract, sender, recipient, amount);

  // Stop impersonating the account
  await network.provider.request({
    method: "hardhat_stopImpersonatingAccount",
    params: [sender],
  });
};

// Use ES module export syntax for better TypeScript compatibility
export { fundContract };
