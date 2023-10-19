pragma solidity >=0.8.6;

import '../libraries/Trade.sol';
import '../libraries/FinMath.sol';

import '@solmate/utils/FixedPointMathLib.sol';

abstract contract PoolERC20 {
    using FinMath for uint;

    event Transfer(address indexed from, address indexed to, uint amount);

    event Approval(address indexed owner, address indexed spender, uint amount);

    string public name;

    string public symbol;

    uint8 public decimals;

    uint public totalSupply;

    // These 2 variables arguably belong to the pool, but we need them there a level below

    // trader liquidities are the liquidities currently used by the traders
    uint public traderLiquidities;
    // total liquidies are the liquidities needed to secure the trader trades
    // if totalLiquidities is higher than traderLiquidities, the traders are making money
    // if totalLiquidities is lower than traderLiquidities, the traders are losing money
    uint public totalLiquidities;

    mapping(address => uint) public balanceOf;

    mapping(address => mapping(address => uint)) public allowance;

    // for each user, we keep track of the average value of their shares
    // this let us compute their PnL easily.
    mapping(address => uint) internal averageSharesValue;

    // the debt for each user
    mapping(address => uint) public debt;

    uint internal constant PRECISION = 1e18;

    uint internal INITIAL_CHAIN_ID;

    bytes32 internal INITIAL_DOMAIN_SEPARATOR;

    uint24 public constant collateralRatio = 11000; // in bps (1e4)

    mapping(address => uint) public nonces;

    function initialize(
        string memory _name,
        string memory _symbol,
        uint8 _decimals
    ) internal {
        name = _name;
        symbol = _symbol;
        decimals = _decimals;

        INITIAL_CHAIN_ID = block.chainid;
        INITIAL_DOMAIN_SEPARATOR = computeDomainSeparator();
    }

    function approve(
        address spender,
        uint amount
    ) public virtual returns (bool) {
        allowance[msg.sender][spender] = amount;

        emit Approval(msg.sender, spender, amount);

        return true;
    }

    // @deprecated to be removed
    function sharesValue(uint shares) public view returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                shares,
                totalLiquidities,
                traderLiquidities
            );
    }

    function sharesToLiquidity(uint shares) public view returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                shares,
                totalLiquidities,
                traderLiquidities
            );
    }

    function liquidityToShares(uint liquidities) public view returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                liquidities,
                traderLiquidities,
                totalLiquidities
            );
    }

    function isLiquidatable(address owner) public view returns (bool) {
        if (debt[owner] == 0) return false;
        return sharesValue(balanceOf[owner]) < debt[owner].bps(collateralRatio);
    }

    function transfer(address to, uint amount) public virtual returns (bool) {
        balanceOf[msg.sender] -= amount;
        require(!isLiquidatable(msg.sender), 'UW');

        averageSharesValue[to] = _recomputeAverageSharesValue(to, amount);
        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            balanceOf[to] += amount;
        }

        emit Transfer(msg.sender, to, amount);

        return true;
    }

    function transferFrom(
        address from,
        address to,
        uint amount
    ) public virtual returns (bool) {
        uint allowed = allowance[from][msg.sender]; // Saves gas for limited approvals.

        if (allowed != type(uint).max)
            allowance[from][msg.sender] = allowed - amount;

        balanceOf[from] -= amount;

        require(!isLiquidatable(msg.sender), 'UW');
        averageSharesValue[to] = _recomputeAverageSharesValue(to, amount);
        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            balanceOf[to] += amount;
        }

        emit Transfer(from, to, amount);

        return true;
    }

    function permit(
        address owner,
        address spender,
        uint value,
        uint deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) public virtual {
        require(deadline >= block.timestamp, 'PERMIT_DEADLINE_EXPIRED');

        // Unchecked because the only math done is incrementing
        // the owner's nonce which cannot realistically overflow.
        unchecked {
            address recoveredAddress = ecrecover(
                keccak256(
                    abi.encodePacked(
                        '\x19\x01',
                        DOMAIN_SEPARATOR(),
                        keccak256(
                            abi.encode(
                                keccak256(
                                    'Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)'
                                ),
                                owner,
                                spender,
                                value,
                                nonces[owner]++,
                                deadline
                            )
                        )
                    )
                ),
                v,
                r,
                s
            );

            require(
                recoveredAddress != address(0) && recoveredAddress == owner,
                'INVALID_SIGNER'
            );

            allowance[recoveredAddress][spender] = value;
        }

        emit Approval(owner, spender, value);
    }

    function DOMAIN_SEPARATOR() public view virtual returns (bytes32) {
        return
            block.chainid == INITIAL_CHAIN_ID
                ? INITIAL_DOMAIN_SEPARATOR
                : computeDomainSeparator();
    }

    function computeDomainSeparator() internal view virtual returns (bytes32) {
        return
            keccak256(
                abi.encode(
                    keccak256(
                        'EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)'
                    ),
                    keccak256(bytes(name)),
                    keccak256('1'),
                    block.chainid,
                    address(this)
                )
            );
    }

    function _recomputeAverageSharesValue(
        address to,
        uint amount
    ) internal view returns (uint) {
        unchecked {
            return
                FixedPointMathLib.mulDivDown(
                    FixedPointMathLib.mulDivDown(
                        balanceOf[to],
                        averageSharesValue[to],
                        PRECISION
                    ) + sharesValue(amount),
                    PRECISION,
                    balanceOf[to] + amount
                );
        }
    }

    function _mint(address to, uint amount) internal virtual {
        totalSupply += amount;
        averageSharesValue[to] = _recomputeAverageSharesValue(to, amount);
        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            balanceOf[to] += amount;
        }

        emit Transfer(address(0), to, amount);
    }

    function _burn(address from, uint amount) internal virtual {
        balanceOf[from] -= amount;

        // Cannot underflow because a user's balance
        // will never be larger than the total supply.
        unchecked {
            totalSupply -= amount;
        }

        emit Transfer(from, address(0), amount);
    }
}
