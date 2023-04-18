pragma solidity ^0.8.6;

library Trade {
    struct Info {
        uint collateral;
        uint debt; // amount invested in the pool, can be higher than the collateral in case of leverage
    }
}
