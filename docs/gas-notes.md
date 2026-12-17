# Gas notes

The guard keeps one uint256 per account plus owner, pause, and operator storage.

## Storage

- `_markerBlock` cold write: about 20k gas on first arm per account.
- Warm rewrite in the same transaction: about 5k gas.
- `clear()` deletes the slot and returns part of the storage deposit.
- `guarded()` reads one slot and reverts before returning when live.

## Call paths

`guarded()` is a view call. It does not write state and does not consume a marker.
`arm()` and `clear()` are state changes and need a transaction.
Batch checks read one slot per account and revert on the first live marker.

## Practical bounds

`MAX_BATCH` is 64 to keep view calls inside common RPC gas caps.
A stale marker costs one read on later blocks and can be cleared by the owner or account.
Operators add one cold SLOAD on `armFor` and `clearFor`.
