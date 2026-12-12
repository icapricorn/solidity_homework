// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/StorageSlot.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

contract AuctionMarket is
    Initializable,
    UUPSUpgradeable,
    OwnableUpgradeable,
    ReentrancyGuard
{
    using SafeERC20 for IERC20;

    struct Auction {
        address seller;
        address nftContract;
        uint256 tokenId;
        address highestBidder;
        address highestBidToken; // address(0) 表示 ETH
        uint256 highestBidAmount;
        uint256 endTime;
        bool settled;
    }

    // ReentrancyGuard 在 OpenZeppelin v5 中使用的固定存储槽
    // keccak256(abi.encode(uint256(keccak256("openzeppelin.storage.ReentrancyGuard")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant REENTRANCY_GUARD_STORAGE_SLOT =
        0x9b779b17422d0df92223018b32b4d1fa46e071723d6817e2486d003becc55f00;
    uint256 private constant NOT_ENTERED = 1;

    AggregatorV3Interface public ethUsdFeed;
    mapping(address => AggregatorV3Interface) public tokenFeeds; // ERC20 => USD 喂价
    mapping(uint256 => Auction) public auctions;
    uint256 public nextAuctionId;

    event AuctionCreated(uint256 indexed auctionId, address indexed seller, address nftContract, uint256 tokenId, uint256 endTime);
    event BidPlaced(uint256 indexed auctionId, address indexed bidder, address token, uint256 amount, uint256 usdValue);
    event AuctionSettled(uint256 indexed auctionId, address winner, uint256 amount);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address _ethUsdFeed) public initializer {
        __Ownable_init(msg.sender);

        // 在代理上下文中手动初始化 ReentrancyGuard 的存储槽为 NOT_ENTERED
        StorageSlot.getUint256Slot(REENTRANCY_GUARD_STORAGE_SLOT).value = NOT_ENTERED;

        ethUsdFeed = AggregatorV3Interface(_ethUsdFeed);
    }

    function _authorizeUpgrade(address) internal override onlyOwner {}

    // ========== 价格换算 ==========

    function getEthUsdPrice() public view returns (uint256) {
        (, int256 answer,,,) = ethUsdFeed.latestRoundData();
        require(answer > 0, "Invalid price");
        return uint256(answer); // 精度通常为 8
    }

    function getTokenUsdPrice(address token) public view returns (uint256) {
        AggregatorV3Interface feed = tokenFeeds[token];
        require(address(feed) != address(0), "No feed");
        (, int256 answer,,,) = feed.latestRoundData();
        require(answer > 0, "Invalid price");
        return uint256(answer); // 精度通常为 8
    }

    function getBidValueInUsd(address bidToken, uint256 amount) public view returns (uint256) {
        if (bidToken == address(0)) {
            return (amount * getEthUsdPrice()) / 1e8; // ETH 18 位 * 价格 8 位 / 1e8 = USD 18 位
        } else {
            uint8 decimals = IERC20Metadata(bidToken).decimals();
            return (amount * getTokenUsdPrice(bidToken)) / (10 ** decimals);
        }
    }

    // ========== 拍卖核心 ==========

    function createAuction(address nftContract, uint256 tokenId, uint256 duration) external returns (uint256) {
        IERC721(nftContract).transferFrom(msg.sender, address(this), tokenId);

        uint256 auctionId = nextAuctionId++;
        auctions[auctionId] = Auction({
            seller: msg.sender,
            nftContract: nftContract,
            tokenId: tokenId,
            highestBidder: address(0),
            highestBidToken: address(0),
            highestBidAmount: 0,
            endTime: block.timestamp + duration,
            settled: false
        });

        emit AuctionCreated(auctionId, msg.sender, nftContract, tokenId, block.timestamp + duration);
        return auctionId;
    }

    function bid(uint256 auctionId, address bidToken, uint256 amount) external payable nonReentrant {
        Auction storage a = auctions[auctionId];
        require(block.timestamp < a.endTime, "Auction ended");
        require(!a.settled, "Already settled");

        if (bidToken == address(0)) {
            require(msg.value == amount, "ETH amount mismatch");
        } else {
            require(msg.value == 0, "No ETH for ERC20 bid");
            IERC20(bidToken).safeTransferFrom(msg.sender, address(this), amount);
        }

        uint256 newUsd = getBidValueInUsd(bidToken, amount);
        uint256 currentUsd = a.highestBidAmount == 0
            ? 0
            : getBidValueInUsd(a.highestBidToken, a.highestBidAmount);

        require(newUsd > currentUsd, "Bid too low in USD terms");

        // 退还前最高出价者
        if (a.highestBidder != address(0)) {
            _refund(a.highestBidToken, a.highestBidder, a.highestBidAmount);
        }

        a.highestBidder = msg.sender;
        a.highestBidToken = bidToken;
        a.highestBidAmount = amount;

        emit BidPlaced(auctionId, msg.sender, bidToken, amount, newUsd);
    }

    function settleAuction(uint256 auctionId) external nonReentrant {
        Auction storage a = auctions[auctionId];
        require(block.timestamp >= a.endTime, "Not ended");
        require(!a.settled, "Already settled");

        a.settled = true;

        if (a.highestBidder == address(0)) {
            // 无人出价，NFT 退回卖家
            IERC721(a.nftContract).transferFrom(address(this), a.seller, a.tokenId);
        } else {
            IERC721(a.nftContract).transferFrom(address(this), a.highestBidder, a.tokenId);
            _payout(a.highestBidToken, a.seller, a.highestBidAmount);
        }

        emit AuctionSettled(auctionId, a.highestBidder, a.highestBidAmount);
    }

    function _refund(address token, address to, uint256 amount) internal {
        if (token == address(0)) {
            (bool ok,) = to.call{value: amount}("");
            require(ok, "ETH refund failed");
        } else {
            IERC20(token).safeTransfer(to, amount);
        }
    }

    function _payout(address token, address to, uint256 amount) internal {
        _refund(token, to, amount);
    }

    // ========== 管理 ==========

    function setTokenFeed(address token, address feed) external onlyOwner {
        tokenFeeds[token] = AggregatorV3Interface(feed);
    }

    receive() external payable {}
}