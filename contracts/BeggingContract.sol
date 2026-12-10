// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract BeggingContract {
    address public owner;

    // 捐赠记录
    mapping(address => uint256) public donations;

    // 事件：记录每次捐赠的地址和金额
    event Donation(address indexed donor, uint256 amount);

    // 事件：提款
    event Withdrawn(address indexed owner, uint256 amount);

    // ---------- 时间限制 ----------
    uint256 public startTime;
    uint256 public endTime;

    // 排行榜候选地址（去重）
    address[] private donors;
    mapping(address => bool) private isDonor;

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner");
        _;
    }

    constructor(uint256 _startTime, uint256 _endTime) {
        require(_startTime < _endTime, "Invalid time range");
        owner = msg.sender;
        startTime = _startTime;
        endTime = _endTime;
    }

    modifier withinDonationWindow() {
        require(block.timestamp >= startTime, "Donation not started");
        require(block.timestamp <= endTime, "Donation ended");
        _;
    }

    /**
     * @dev 捐赠以太币，payable 接收 ETH，记录金额并触发事件
     */
    function donate() public payable withinDonationWindow {
        require(msg.value > 0, "Donation must be > 0");

        if (!isDonor[msg.sender]) {
            isDonor[msg.sender] = true;
            donors.push(msg.sender);
        }

        donations[msg.sender] += msg.value;

        emit Donation(msg.sender, msg.value);
    }

    /**
     * @dev 所有者提款，使用 address.transfer
     * payable(owner) 将 address 转为 address payable 才能调用 transfer
     */
    function withdraw() public onlyOwner {
        uint256 balance = address(this).balance;
        require(balance > 0, "No funds");

        // 使用 transfer 转账，失败自动 revert
        payable(owner).transfer(balance);

        emit Withdrawn(owner, balance);
    }

    function getDonation(address donor) public view returns (uint256) {
        return donations[donor];
    }

    function getTop3()
        public
        view
        returns (address[3] memory topAddrs, uint256[3] memory topAmounts)
    {
        for (uint256 i = 0; i < donors.length; i++) {
            uint256 amt = donations[donors[i]];
            address addr = donors[i];

            if (amt > topAmounts[0]) {
                topAmounts[2] = topAmounts[1];
                topAddrs[2] = topAddrs[1];
                topAmounts[1] = topAmounts[0];
                topAddrs[1] = topAddrs[0];
                topAmounts[0] = amt;
                topAddrs[0] = addr;
            } else if (amt > topAmounts[1]) {
                topAmounts[2] = topAmounts[1];
                topAddrs[2] = topAddrs[1];
                topAmounts[1] = amt;
                topAddrs[1] = addr;
            } else if (amt > topAmounts[2]) {
                topAmounts[2] = amt;
                topAddrs[2] = addr;
            }
        }
    }

    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }

    function getDonorCount() public view returns (uint256) {
        return donors.length;
    }

    function isDonationOpen() public view returns (bool) {
        return block.timestamp >= startTime && block.timestamp <= endTime;
    }
}