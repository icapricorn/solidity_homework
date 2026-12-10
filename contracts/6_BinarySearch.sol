// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract BinarySearch {
    /**
     * @dev 在升序数组中查找目标值
     * @param nums   升序有序数组
     * @param target 目标值
     * @return 目标值下标，不存在返回 -1
     */
    function search(
        uint256[] memory nums,
        uint256 target
    ) public pure returns (int256) {
        uint256 left = 0;
        uint256 right = nums.length;

        // 用 [left, right) 左闭右开区间，避免空数组时 right-1 下溢
        while (left < right) {
            uint256 mid = left + (right - left) / 2;
            if (nums[mid] == target) {
                return int256(mid);
            } else if (nums[mid] < target) {
                left = mid + 1;
            } else {
                right = mid;
            }
        }
        return -1;
    }
}