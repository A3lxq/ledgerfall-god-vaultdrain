# Ledgerfall Labs -- GodVault

![banner](banner.jpeg)

**Difficulty: God tier (capstone).** Eighth and final box of
**Ledgerfall**, a new 8-tier blockchain/smart-contract security game
-- a separate ladder from
[The Halcyon Protocol](https://github.com/A3lxq?tab=repositories&q=synnefo-)
series.

This box: a local Anvil (Foundry) devnet running `GovToken.sol`,
`GodAMM.sol` (the same manipulable constant-product pool as Case 6),
and `GodVault.sol`, whose `claimReward()` combines two of this game's
earlier bug classes in one function: it sizes its payout from the
AMM's raw spot price, and sends that payout via a raw `call` before
updating its own bookkeeping. Spike the price, then reenter the claim
for as long as the vault's real ETH lasts. 10 real flags, no decoys.

> "The price only has to be wrong for as long as one transaction
> takes, and the payout only has to be wrong once to be collected as
> many times as the vault's real ETH holds out for." — see
> [`STORY.md`](STORY.md) for the full case file.

## Running it

This box is built and provisioned per-team by
[ctf-orchestrator](https://github.com/A3lxq/CTF-orchestrator) (Docker
backend) -- this repo holds the box's own source, which the
orchestrator pulls in as a git submodule under its own
`boxes-src/ledgerfall-god-vaultdrain/`.

To build and run it standalone for testing (from this repo's root):
```bash
docker build -t ctf-boxes/ledgerfall-god-vaultdrain:latest -f docker/Dockerfile .
docker run -d -e CTF_SECRET=<any-string> \
    -p 8545:8545 -p 8547:8547 -p 2222:22 \
    ctf-boxes/ledgerfall-god-vaultdrain:latest
```

Then point any `web3.py`/Foundry client at `http://<host>:8545`, and
`curl http://<host>:8547/` for the banner (all three contracts'
addresses, ABI, source, and a set of pre-funded dev accounts) and
`curl http://<host>:8547/flags` for live flag status.

## More

- [`STORY.md`](STORY.md) — the in-universe case file
