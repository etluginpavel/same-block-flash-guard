# Deployment checklist

1. Compile with `./script/compile.sh`.
2. Confirm `solc --version` is 0.8.20 or newer.
3. Deploy `SameBlockFlashGuard`.
4. Record the deployed address and bytecode hash.
5. Verify `owner()` is the intended multisig.
6. Run `guarded()` from a clean account.
7. Arm and confirm `guarded()` reverts in the same block.
8. Wait one block and confirm `guarded()` passes.
9. Clear the stale marker.
10. Confirm `guardStatus` reports `(false, 0, false)`.
11. Publish the ABI next to the address.
12. Add the address to monitoring.
