pragma solidity ^0.8.6;

library Pack {
    int24 constant MIN_INT24 = -8388608;
    int24 constant MAX_INT24 = 8388607;

    uint24 constant MAX_UINT24 = 0xFFFFFF;

    // Function to pack an address and an int24 into a byte32
    function packMint(
        int24 _int24,
        uint96 _uint96
    ) internal pure returns (bytes32) {
        uint256 int24AsUint = uint24(_int24) & MAX_UINT24;
        if (_int24 < 0) {
            // If the int24 is negative, extend the sign to the full uint256.
            int24AsUint |= uint256(uint24(MAX_INT24)) << 24;
        }
        return (bytes32(uint256(_uint96) << 96)) | bytes32(int24AsUint);
    }
    // Function to unpack a byte32 into an uint96 and an int24
    function unpackMint(bytes32 _bytes) internal pure returns (int24, uint96) {
        uint96 _uint96 = uint96(uint256(_bytes) >> 96);
        int24 _int24 = int24(uint24((uint256(_bytes) & MAX_UINT24)));
        if (uint24(_int24) & uint24(MAX_INT24) != 0) {
            // If the most significant bit of the int24 is set, extend the sign.
            _int24 = int24(uint24(_int24) | ~MAX_UINT24);
        }
        return (_int24, _uint96);
    }

    // Function to pack an uint128 and an int24 into a byte32
    function packBurn(
        int24 _int24,
        uint128 _uint128
    ) internal pure returns (bytes32) {
        uint256 int24AsUint = uint24(_int24) & MAX_UINT24;
        if (_int24 < 0) {
            // If the int24 is negative, extend the sign to the full uint256.
            int24AsUint |= uint256(uint24(MAX_UINT24)) << 24;
        }
        return (bytes32(uint256(_uint128) << 128)) | bytes32(int24AsUint);
    }

    // Function to unpack a byte32 into an uint128 and an int24
    function unpackBurn(bytes32 _bytes) internal pure returns (int24, uint128) {
        uint128 _uint128 = uint128(uint256(_bytes) >> 128);
        int24 _int24 = int24(uint24((uint256(_bytes) & MAX_UINT24)));
        if (uint24(_int24) & uint24(MAX_INT24) != 0) {
            // If the most significant bit of the int24 is set, extend the sign.
            _int24 = int24(uint24(_int24) | ~MAX_UINT24);
        }
        return (_int24, _uint128);
    }
}
