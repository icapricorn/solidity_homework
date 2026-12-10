// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract IntToRoman {
    function intToRoman(uint256 num) public pure returns (string memory) {
        require(num >= 1 && num <= 3999, "num must be 1..3999");

        uint256[13] memory values = [
            uint256(1000), 900, 500, 400,
            100, 90, 50, 40,
            10, 9, 5, 4, 1
        ];
        bytes[13] memory symbols = [
            bytes("M"),  bytes("CM"), bytes("D"),  bytes("CD"),
            bytes("C"),  bytes("XC"), bytes("L"),  bytes("XL"),
            bytes("X"),  bytes("IX"), bytes("V"),  bytes("IV"),
            bytes("I")
        ];

        // 最长 15 字节（MMMDCCCLXXXVIII），预留 16 字节缓冲
        bytes memory buf = new bytes(16);
        uint256 pos = 0;

        for (uint256 i = 0; i < 13; i++) {
            while (num >= values[i]) {
                num -= values[i];
                bytes memory sym = symbols[i];
                for (uint256 j = 0; j < sym.length; j++) {
                    buf[pos++] = sym[j];
                }
            }
        }

        // 按实际长度截断
        bytes memory result = new bytes(pos);
        for (uint256 k = 0; k < pos; k++) {
            result[k] = buf[k];
        }
        return string(result);
    }
}