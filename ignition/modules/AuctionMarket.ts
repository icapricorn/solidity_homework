import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const AuctionMarketModule = buildModule("AuctionMarketModule", (m) => {
  // 1. 先部署 NFT 合约，初始 owner 为部署账户
  const nft = m.contract("AuctionNFT", [m.getAccount(0)]);

  // 2. 获取 ETH/USD 喂价地址，默认使用 Sepolia 的地址
  const ethUsdFeed = m.getParameter(
    "ethUsdFeed",
    "0x694AA1769357215DE4FAC081bf1f309aDC325306" // Sepolia ETH/USD
  );

  // 3. 部署拍卖市场实现合约（逻辑合约）
  const implementation = m.contract("AuctionMarket");

  // 4. 使用 Ignition 内置方法编码 initialize 调用
  const initCalldata = m.encodeFunctionCall(implementation, "initialize", [ethUsdFeed]);

  // 5. 部署 ERC1967Proxy，构造参数为 (实现地址, 初始化 calldata)
  const proxy = m.contract("ERC1967Proxy", [implementation, initCalldata]);

  // 6. 返回 NFT、代理（对外交互地址）和实现合约（便于后续升级）
  return { nft, proxy, implementation };
});

export default AuctionMarketModule;