// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract MergeSortedArray {
    /**
     * @dev 原地合并两个有序数组到 nums1
     * @param nums1 长度为 m+n 的数组，前 m 个为有效元素，后 n 个为占位
     * @param m     nums1 有效元素个数
     * @param nums2 长度为 n 的有序数组
     * @param n     nums2 元素个数
     */
    function merge(
        uint256[] memory nums1,
        uint256 m,
        uint256[] memory nums2,
        uint256 n
    ) public pure returns (uint256[] memory) {
        require(nums1.length == m + n, "nums1 length must be m+n");
        require(nums2.length == n, "nums2 length must be n");

        // 从后往前双指针
        int256 i = int256(m) - 1;      // nums1 有效末尾
        int256 j = int256(n) - 1;      // nums2 末尾
        int256 k = int256(m + n) - 1;  // 写入位置

        while (j >= 0) {
            if (i >= 0 && nums1[uint256(i)] > nums2[uint256(j)]) {
                nums1[uint256(k)] = nums1[uint256(i)];
                i--;
            } else {
                nums1[uint256(k)] = nums2[uint256(j)];
                j--;
            }
            k--;
        }
        // nums1 剩余部分天然已在正确位置，无需处理

        return nums1;
    }
}