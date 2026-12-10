// SPDX-License-Identifier: GPL-3.0

pragma solidity >=0.7.0 <0.9.0;

contract Voting {
    // 一个mapping来存储候选人的得票数
    mapping(address => uint256) public voters;
    address[] public votersArr;
    
    // 一个vote函数，允许用户投票给某个候选人
    function vote(address a) public {
        voters[a] += 1;
        votersArr.push(a);
    }

    // 一个getVotes函数，返回某个候选人的得票数
    function getVotes (address a) public view returns (uint256) {
        return voters[a];
    }

    // 一个resetVotes函数，重置所有候选人的得票数
    function resetVotes() public {
        uint256 len = votersArr.length;
        for (uint i = 0; i < len; i++) {
            voters[votersArr[i]] = 0;
        }
    }
}