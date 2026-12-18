# same-block-flash-guard

A small Solidity guard for contracts that want a same-block reentrancy marker around flash-sensitive paths. `guarded()` is a view check: it reverts when the caller still carries a marker for `block.number`.

## Quick start

```bash
git clone https://github.com/etluginpavel/same-block-flash-guard
cd same-block-flash-guard
./script/compile.sh
```

Expected tail:

```text
solc, the solidity compiler commandline interface
Version: 0.8.20+commit...
artifacts written to .../build
```

No package manager, no imports, no framework.

## API

| Function | Kind | Result |
| --- | --- | --- |
| `guarded()` | view | Reverts with `SameBlockReentry` when `msg.sender` is marked now |
| `guardedFor(address)` | view | Same check for a named account |
| `guardedBatch(address[])` | view | Checks up to `MAX_BATCH` accounts |
| `arm()` | write | Stores `block.number` for `msg.sender` |
| `clear()` | write | Removes the caller marker, including stale markers |
| `guardStatus(address)` | view | Returns `(marked, blockNumber, live)` |

Admin helpers: `setOperator`, `setPaused`, `transferOwnership`.

## Marker lifecycle

```solidity
guard.arm();            // marker = block.number
guard.guarded();        // reverts in the same block
// next block: marker is stale, guarded() passes
guard.clear();          // removes stale marker
```

A stale marker does not block later blocks. The guard only rejects the current block. Clear stale markers when you need the storage slot back.

## Batch checks

`guardedBatch` reverts on the first marked account and returns `true[]` when every account is clear. Empty batches and batches over `MAX_BATCH` revert before any account is read.

## Project layout

- `src/SameBlockFlashGuard.sol` - self-contained contract
- `script/compile.sh` - solc ABI and bytecode build
- `docs/gas-notes.md` - storage and call costs
- `docs/deployment-checklist.md` - release checks

## Development

```bash
solc --version
./script/compile.sh
```

The compile script writes `build/SameBlockFlashGuard.abi` and `build/SameBlockFlashGuard.bin`. Run it after any contract edit.

## Limits

The marker is per account and per block. It is not a general reentrancy lock and does not protect cross-contract paths that never call `arm()`. Pausing blocks new markers but leaves existing checks active.
