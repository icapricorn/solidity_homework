// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract RomanToInt {
    /// @dev 单个罗马字符 → 数值
    function charToValue(bytes1 c) internal pure returns (uint256) {
        if (c == "I") return 1;
        if (c == "V") return 5;
        if (c == "X") return 10;
        if (c == "L") return 50;
        if (c == "C") return 100;
        if (c == "D") return 500;
        if (c == "M") return 1000;
        revert("invalid roman char");
    }

    function romanToInt(string memory s) public pure returns (uint256) {
        bytes memory b = bytes(s);
        require(b.length > 0, "empty string");

        uint256 total = 0;
        for (uint256 i = 0; i < b.length; i++) {
            uint256 cur = charToValue(b[i]);
            // 若当前值小于右侧值，则做减法
            if (i + 1 < b.length && cur < charToValue(b[i + 1])) {
                total -= cur;
            } else {
                total += cur;
            }
        }
        return total;
    }
}