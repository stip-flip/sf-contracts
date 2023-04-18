pragma solidity >=0.8.6;

struct PriceData {
    // wad
    uint price;
    uint timestamp;
}

interface IOracle {
    event NewValue(uint value, uint timestamp);

    function deviation() external view returns (uint24);

    function decimals() external view returns (uint8);

    function getPrice() external view returns (PriceData memory);

    function getName() external view returns (string memory);
}
