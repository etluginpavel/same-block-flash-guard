// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title SameBlockFlashGuard
/// @notice Rejects calls from accounts carrying a same-block reentrancy marker.
/// @dev The marker is scoped to an account and expires automatically when the block changes.
contract SameBlockFlashGuard {
    /// @notice Maximum number of accounts accepted by a batch helper.
    uint256 public constant MAX_BATCH = 64;

    /// @notice Current owner and pause administrator.
    address public owner;

    /// @notice When true, marker writes are disabled.
    bool public paused;

    /// @notice Operator allowlist for marker administration.
    mapping(address => bool) private _operators;

    /// @notice Block number at which an account was last armed.
    mapping(address => uint256) private _markerBlock;

    /// @notice Emitted when ownership is transferred.
    event OwnerChanged(address indexed previousOwner, address indexed newOwner);

    /// @notice Emitted when an operator is added or removed.
    event OperatorChanged(address indexed operator, bool allowed);

    /// @notice Emitted when a same-block marker is armed.
    event MarkerArmed(address indexed account, uint256 indexed blockNumber);

    /// @notice Emitted when a marker is cleared.
    event MarkerCleared(address indexed account, uint256 indexed blockNumber);

    /// @notice Emitted when marker writes are paused.
    event GuardPaused(address indexed account);

    /// @notice Emitted when marker writes are resumed.
    event GuardUnpaused(address indexed account);

    /// @notice Thrown when the caller lacks the required role.
    error Unauthorized(address caller);

    /// @notice Thrown when a zero address is supplied.
    error ZeroAddress();

    /// @notice Thrown when marker writes are paused.
    error ContractPaused();

    /// @notice Thrown when a same-block marker is already present.
    error AlreadyArmed(address account, uint256 blockNumber);

    /// @notice Thrown when an account has no marker to clear.
    error NotArmed(address account, uint256 blockNumber);

    /// @notice Thrown when a batch exceeds MAX_BATCH.
    error BatchTooLarge(uint256 supplied, uint256 maximum);

    /// @notice Thrown when an empty batch is supplied.
    error EmptyBatch();

    /// @notice Thrown when guarded() sees a live same-block marker.
    error SameBlockReentry(address account, uint256 blockNumber);

    /// @notice Restricts access to the owner.
    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized(msg.sender);
        _;
    }

    /// @notice Restricts access to the owner or an operator.
    modifier onlyOperator() {
        if (msg.sender != owner && !_operators[msg.sender]) {
            revert Unauthorized(msg.sender);
        }
        _;
    }

    /// @notice Restricts marker writes while paused.
    modifier whenNotPaused() {
        if (paused) revert ContractPaused();
        _;
    }

    /// @notice Sets the deployer as owner.
    constructor() {
        owner = msg.sender;
        emit OwnerChanged(address(0), msg.sender);
    }

    /// @notice Reverts when the caller has a live same-block marker.
    /// @return True when the caller is clear.
    function guarded() external view returns (bool) {
        _requireNotMarked(msg.sender);
        return true;
    }

    /// @notice Reverts when account has a live same-block marker.
    /// @param account Address to inspect.
    /// @return True when the account is clear.
    function guardedFor(address account) external view returns (bool) {
        if (account == address(0)) revert ZeroAddress();
        _requireNotMarked(account);
        return true;
    }

    /// @notice Checks a bounded list of accounts for live markers.
    /// @param accounts Addresses to inspect.
    /// @return results True for every clear account; reverts on the first marked account.
    function guardedBatch(address[] calldata accounts)
        external
        view
        returns (bool[] memory results)
    {
        uint256 length = accounts.length;
        if (length == 0) revert EmptyBatch();
        if (length > MAX_BATCH) revert BatchTooLarge(length, MAX_BATCH);

        results = new bool[](length);
        for (uint256 i = 0; i < length; i++) {
            address account = accounts[i];
            if (account == address(0)) revert ZeroAddress();
            _requireNotMarked(account);
            results[i] = true;
        }
    }

    /// @notice Arms a same-block marker for the caller.
    /// @return blockNumber The block number stored in the marker.
    function arm() external whenNotPaused returns (uint256) {
        return _arm(msg.sender);
    }

    /// @notice Arms a same-block marker for account.
    /// @param account Address to arm.
    /// @return blockNumber The block number stored in the marker.
    function armFor(address account) external onlyOperator whenNotPaused returns (uint256) {
        if (account == address(0)) revert ZeroAddress();
        return _arm(account);
    }

    /// @notice Clears the caller marker, including stale markers from prior blocks.
    /// @return blockNumber The block number that was stored.
    function clear() external returns (uint256) {
        return _clear(msg.sender);
    }

    /// @notice Clears account marker, including stale markers from prior blocks.
    /// @param account Address to clear.
    /// @return blockNumber The block number that was stored.
    function clearFor(address account) external onlyOperator returns (uint256) {
        if (account == address(0)) revert ZeroAddress();
        return _clear(account);
    }

    /// @notice Returns the stored marker block for account.
    /// @param account Address to inspect.
    /// @return blockNumber Zero when no marker is stored.
    function markerBlock(address account) external view returns (uint256 blockNumber) {
        return _markerBlock[account];
    }

    /// @notice Returns whether account has any stored marker.
    /// @param account Address to inspect.
    /// @return marked True when a marker is stored.
    function isMarked(address account) external view returns (bool marked) {
        return _markerBlock[account] != 0;
    }

    /// @notice Returns whether account has a marker for the current block.
    /// @param account Address to inspect.
    /// @return marked True when the stored marker equals block.number.
    function isMarkedNow(address account) external view returns (bool marked) {
        return _markerBlock[account] == block.number;
    }

    /// @notice Returns a compact status tuple for account.
    /// @param account Address to inspect.
    /// @return marked True when any marker is stored.
    /// @return blockNumber Stored marker block, or zero.
    /// @return live True when the marker matches the current block.
    function guardStatus(address account)
        external
        view
        returns (bool marked, uint256 blockNumber, bool live)
    {
        blockNumber = _markerBlock[account];
        marked = blockNumber != 0;
        live = blockNumber == block.number;
    }

    /// @notice Adds or removes an operator.
    /// @param operator Address to update.
    /// @param allowed True to allow marker administration.
    function setOperator(address operator, bool allowed) external onlyOwner {
        if (operator == address(0)) revert ZeroAddress();
        _operators[operator] = allowed;
        emit OperatorChanged(operator, allowed);
    }

    /// @notice Pauses or resumes marker writes.
    /// @param shouldPause True to pause writes.
    function setPaused(bool shouldPause) external onlyOwner {
        paused = shouldPause;
        if (shouldPause) {
            emit GuardPaused(msg.sender);
        } else {
            emit GuardUnpaused(msg.sender);
        }
    }

    /// @notice Transfers ownership to newOwner.
    /// @param newOwner Address that receives ownership.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        address previousOwner = owner;
        owner = newOwner;
        emit OwnerChanged(previousOwner, newOwner);
    }

    /// @notice Returns whether account is allowed to administer markers.
    /// @param account Address to inspect.
    /// @return allowed True for the owner or an enabled operator.
    function isOperator(address account) external view returns (bool allowed) {
        return account == owner || _operators[account];
    }

    /// @dev Reverts when account has a marker for the current block.
    function _requireNotMarked(address account) internal view {
        uint256 markedAt = _markerBlock[account];
        if (markedAt != 0 && markedAt == block.number) {
            revert SameBlockReentry(account, markedAt);
        }
    }

    /// @dev Stores a marker for account and emits MarkerArmed.
    function _arm(address account) internal returns (uint256 blockNumber) {
        uint256 existing = _markerBlock[account];
        if (existing == block.number) revert AlreadyArmed(account, existing);
        blockNumber = block.number;
        _markerBlock[account] = blockNumber;
        emit MarkerArmed(account, blockNumber);
    }

    /// @dev Deletes a stored marker and emits MarkerCleared.
    function _clear(address account) internal returns (uint256 blockNumber) {
        blockNumber = _markerBlock[account];
        if (blockNumber == 0) revert NotArmed(account, blockNumber);
        delete _markerBlock[account];
        emit MarkerCleared(account, blockNumber);
    }
}
