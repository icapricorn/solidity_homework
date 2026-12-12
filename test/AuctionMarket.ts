import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { network } from "hardhat";
import { encodeFunctionData, getAddress, parseEther, zeroAddress } from "viem";

const { viem, networkHelpers } = await network.create();

describe("AuctionMarket", function () {
  async function deployFixture() {
    const [owner, seller, bidder1, bidder2] = await viem.getWalletClients();

    const nft = await viem.deployContract("AuctionNFT", [owner.account.address]);

    // ETH/USD mock，8 位精度，2000 USD
    const ethFeed = await viem.deployContract("MockV3Aggregator", [8, 2000n * 10n ** 8n]);

    // ERC20 mock，初始代币全部分配给 owner
    const token = await viem.deployContract("ERC20Mock", [
      "MockToken", "MTK", owner.account.address, 1000000n * 10n ** 18n,
    ]);
    // ERC20/USD mock，1 USD
    const tokenFeed = await viem.deployContract("MockV3Aggregator", [8, 1n * 10n ** 8n]);

    const implementation = await viem.deployContract("AuctionMarket");
    const initData = encodeFunctionData({
      abi: implementation.abi,
      functionName: "initialize",
      args: [ethFeed.address],
    });
    const proxy = await viem.deployContract("ERC1967Proxy", [implementation.address, initData]);
    const market = await viem.getContractAt("AuctionMarket", proxy.address);

    // 注册 ERC20 喂价
    await market.write.setTokenFeed([token.address, tokenFeed.address], { account: owner.account });

    return { nft, market, ethFeed, token, tokenFeed, owner, seller, bidder1, bidder2 };
  }

  // 辅助：铸造 NFT 并创建一场时长 1 小时的拍卖，tokenId 固定为 0
  async function createAuction(nft, market, seller, duration = 3600n) {
    await nft.write.safeMint([seller.account.address, "ipfs://nft"]);
    await nft.write.approve([market.address, 0n], { account: seller.account });
    await market.write.createAuction([nft.address, 0n, duration], { account: seller.account });
    return 0n;
  }

  // ---------- 基础拍卖与出价 ----------

  it("should create an auction and accept ETH bid", async function () {
    const { nft, market, seller, bidder1 } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    await market.write.bid([0n, zeroAddress, parseEther("0.1")], {
      account: bidder1.account, value: parseEther("0.1"),
    });

    const updated = await market.read.auctions([0n]);
    assert.equal(getAddress(updated[3]), getAddress(bidder1.account.address));
    assert.equal(updated[5], parseEther("0.1"));
  });

  it("should reject a lower USD bid after a higher one", async function () {
    const { nft, market, seller, bidder1, bidder2 } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    await market.write.bid([0n, zeroAddress, parseEther("0.1")], {
      account: bidder1.account, value: parseEther("0.1"),
    });

    await assert.rejects(
      market.write.bid([0n, zeroAddress, parseEther("0.05")], {
        account: bidder2.account, value: parseEther("0.05"),
      }),
      /Bid too low in USD terms/
    );
  });

  // ---------- ERC20 出价 ----------

  it("should accept ERC20 bid", async function () {
    const { nft, market, token, owner, seller, bidder1 } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    // 代币初始全部在 owner 手中，由 owner 转给 bidder1
    await token.write.transfer([bidder1.account.address, 100n * 10n ** 18n], { account: owner.account });
    await token.write.approve([market.address, 100n * 10n ** 18n], { account: bidder1.account });

    await market.write.bid([0n, token.address, 50n * 10n ** 18n], { account: bidder1.account });

    const updated = await market.read.auctions([0n]);
    assert.equal(getAddress(updated[3]), getAddress(bidder1.account.address));
    assert.equal(getAddress(updated[4]), getAddress(token.address));
    assert.equal(updated[5], 50n * 10n ** 18n);
  });

  it("should reject ERC20 bid when token has no feed", async function () {
    const { nft, market, seller } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    const otherToken = await viem.deployContract("ERC20Mock", [
      "Other", "OTH", seller.account.address, 1000n * 10n ** 18n,
    ]);
    await otherToken.write.approve([market.address, 10n * 10n ** 18n], { account: seller.account });

    await assert.rejects(
      market.write.bid([0n, otherToken.address, 10n * 10n ** 18n], { account: seller.account }),
      /No feed/
    );
  });

  // ---------- 被超越后退款 ----------

  it("should refund previous ETH bidder when outbid", async function () {
    const { nft, market, seller, bidder1, bidder2 } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    const publicClient = await viem.getPublicClient();

    await market.write.bid([0n, zeroAddress, parseEther("0.1")], {
      account: bidder1.account, value: parseEther("0.1"),
    });

    const balAfterFirstBid = await publicClient.getBalance({ address: bidder1.account.address });

    await market.write.bid([0n, zeroAddress, parseEther("0.2")], {
      account: bidder2.account, value: parseEther("0.2"),
    });

    const balAfterRefund = await publicClient.getBalance({ address: bidder1.account.address });

    // 被超越后 bidder1 拿回 0.1 ETH，余额应比第一次出价后更高
    assert.ok(balAfterRefund > balAfterFirstBid);
  });

  it("should refund previous ERC20 bidder when outbid", async function () {
    const { nft, market, token, owner, seller, bidder1, bidder2 } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    // 代币初始全部在 owner 手中，由 owner 分别转给两个 bidder
    await token.write.transfer([bidder1.account.address, 100n * 10n ** 18n], { account: owner.account });
    await token.write.transfer([bidder2.account.address, 100n * 10n ** 18n], { account: owner.account });
    await token.write.approve([market.address, 100n * 10n ** 18n], { account: bidder1.account });
    await token.write.approve([market.address, 100n * 10n ** 18n], { account: bidder2.account });

    await market.write.bid([0n, token.address, 30n * 10n ** 18n], { account: bidder1.account });
    await market.write.bid([0n, token.address, 60n * 10n ** 18n], { account: bidder2.account });

    // bidder1 被超越后拿回 30 MTK，余额回到 100；bidder2 扣除 60 后剩 40
    assert.equal(await token.read.balanceOf([bidder1.account.address]), 100n * 10n ** 18n);
    assert.equal(await token.read.balanceOf([bidder2.account.address]), 40n * 10n ** 18n);
  });

  // ---------- 拍卖结束结算 ----------

  it("should settle auction with winner: NFT to winner, funds to seller", async function () {
    const { nft, market, seller, bidder1 } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    await market.write.bid([0n, zeroAddress, parseEther("0.1")], {
      account: bidder1.account, value: parseEther("0.1"),
    });

    await networkHelpers.time.increase(3601);

    const publicClient = await viem.getPublicClient();
    const sellerBalBefore = await publicClient.getBalance({ address: seller.account.address });
    await market.write.settleAuction([0n]);
    const sellerBalAfter = await publicClient.getBalance({ address: seller.account.address });

    assert.equal(getAddress(await nft.read.ownerOf([0n])), getAddress(bidder1.account.address));
    assert.ok(sellerBalAfter > sellerBalBefore);
  });

  it("should return NFT to seller when no bids", async function () {
    const { nft, market, seller } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    await networkHelpers.time.increase(3601);
    await market.write.settleAuction([0n]);

    assert.equal(getAddress(await nft.read.ownerOf([0n])), getAddress(seller.account.address));
  });

  it("should reject settle before endTime", async function () {
    const { nft, market, seller } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    await assert.rejects(market.write.settleAuction([0n]), /Not ended/);
  });

  it("should reject double settlement", async function () {
    const { nft, market, seller } = await networkHelpers.loadFixture(deployFixture);
    await createAuction(nft, market, seller);

    await networkHelpers.time.increase(3601);
    await market.write.settleAuction([0n]);

    await assert.rejects(market.write.settleAuction([0n]), /Already settled/);
  });

  // ---------- 管理函数 ----------

  it("should reject non-owner setTokenFeed", async function () {
    const { market, token, tokenFeed, seller } = await networkHelpers.loadFixture(deployFixture);

    await assert.rejects(
      market.write.setTokenFeed([token.address, tokenFeed.address], { account: seller.account })
    );
  });
});