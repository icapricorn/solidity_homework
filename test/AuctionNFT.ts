import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { network } from "hardhat";
import { getAddress } from "viem";

const { viem, networkHelpers } = await network.create();
const publicClient = await viem.getPublicClient();

describe("AuctionNFT", function () {
  async function deployFixture() {
    const [owner, recipient, other] = await viem.getWalletClients();
    const nft = await viem.deployContract("AuctionNFT", [owner.account.address]);
    return { nft, owner, recipient, other };
  }

  it("should mint an NFT to the specified address", async function () {
    const { nft, recipient } = await networkHelpers.loadFixture(deployFixture);

    const tx = await nft.write.safeMint([recipient.account.address, "ipfs://test"]);
    await publicClient.waitForTransactionReceipt({ hash: tx });

    assert.equal(getAddress(await nft.read.ownerOf([0n])), getAddress(recipient.account.address));
    assert.equal(await nft.read.tokenURI([0n]), "ipfs://test");
  });

  it("should return correct tokenURI", async function () {
    const { nft, recipient } = await networkHelpers.loadFixture(deployFixture);
    await nft.write.safeMint([recipient.account.address, "ipfs://metadata/1"]);
    assert.equal(await nft.read.tokenURI([0n]), "ipfs://metadata/1");
  });

  it("should support ERC721 and ERC721Metadata interfaces", async function () {
    const { nft } = await networkHelpers.loadFixture(deployFixture);
    // ERC721 interfaceId = 0x80ac58cd, ERC721Metadata = 0x5b5e139f
    assert.equal(await nft.read.supportsInterface(["0x80ac58cd"]), true);
    assert.equal(await nft.read.supportsInterface(["0x5b5e139f"]), true);
    assert.equal(await nft.read.supportsInterface(["0xffffffff"]), false);
  });

  it("should revert tokenURI for nonexistent token", async function () {
    const { nft } = await networkHelpers.loadFixture(deployFixture);
    await assert.rejects(nft.read.tokenURI([999n]));
  });

  it("should transfer NFT between accounts", async function () {
    const { nft, recipient, other } = await networkHelpers.loadFixture(deployFixture);
    await nft.write.safeMint([recipient.account.address, "ipfs://test"]);
    await nft.write.transferFrom(
      [recipient.account.address, other.account.address, 0n],
      { account: recipient.account }
    );
    assert.equal(getAddress(await nft.read.ownerOf([0n])), getAddress(other.account.address));
  });
});