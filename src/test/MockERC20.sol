pragma solidity >=0.7.0;

import '@solmate/tokens/ERC20.sol';

// mock USDC [see bin/exec/act-deploy]
contract MockERC20 is ERC20 {
    constructor(string memory symbol_) ERC20(symbol_, symbol_, 18) {}

    function mintFor(uint wad) external {
        _mint(msg.sender, wad);
    }
}
