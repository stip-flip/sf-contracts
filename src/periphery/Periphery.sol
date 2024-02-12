import '../interfaces/pool/IPoolActions.sol';

contract Periphery {
    function claimAll() public {}

    function claimEnter(
        uint64[] calldata round,
        address pool,
        address recipient
    ) external {
        for (uint i = 0; i < round.length; i++) {
            IPoolActions(pool).claimEnter(round[i], recipient);
        }
    }
}
