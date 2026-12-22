# Case File 8: GodVault

The final contract in Wren Castellano's engagement is the one
Ledgerfall Labs was proudest of: a rewards vault that pays out based on
how much of the company's own governance token you hold, priced by the
company's own on-chain market for it. Two audits in, Wren already knows
exactly what that market's price is worth in a single transaction, and
exactly what happens when a payout goes out before the books catch up.

Nobody at Ledgerfall ever put those two findings in the same sentence.
`claimReward` reads a manipulable spot price to decide how much to pay,
and pays it out with a raw call before it records that the payout
happened -- which means the price only has to be wrong for as long as
one transaction takes, and the payout only has to be wrong once to be
collected as many times as the vault's real ETH holds out for.
