// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract ReverseString {
    /**
     * @dev 反转字符串
     * @param s 输入字符串，例如 "abcde"
     * @return 反转后的字符串，例如 "edcba"
     */
    function reverse(string memory s) public pure returns (string memory) {
        bytes memory b = bytes(s);
        uint256 left = 0;
        uint256 right = b.length;

        // right 为长度时需先减 1 才能指向最后一个字节
        while (left < right) {
            right--;
            if (left >= right) break;
            (b[left], b[right]) = (b[right], b[left]);
            left++;
        }

        return string(b);
    }
}