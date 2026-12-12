import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";
import { encodeFunctionData } from "viem";

const AuctionMarketModule = buildModule("AuctionMarketModule", (m) => {
  const ethUsdFeed = m.getParameter(
    "ethUsdFeed",
    "0x694AA1769357215DE4FAC081bf1f309aDC325306" // Sepolia ETH/USD
  );

  const implementation = m.contract("AuctionMarket");

  const initCalldata = encodeFunctionData({
    abi: implementation.abi,
    functionName: "initialize",
    args: [ethUsdFeed],
  });

  const proxy = m.contract("ERC1967Proxy", [implementation, initCalldata]);

  return { proxy, implementation };
});

export default AuctionMarketModule;