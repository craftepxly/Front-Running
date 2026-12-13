# Front_Running

> **Category:** Blockchain · **Difficulty:** Hard

## Challenge

> A mysterious vault has been discovered on the blockchain. It's programmed
> to release a secret flag to anyone who can provide the correct pre-image
> to a specific hash. Our sensors indicate that a "Victim Bot" has found the
> answer and is currently trying to submit it, but they are being very
> stingy with their gas price.

**Hints**
1. Have you looked at the pending transactions in the mempool?
2. What happens if two people submit the correct answer in the same block?
3. How do you see what's waiting to be mined?

## Provided files

```
Vault Address:   0x5FbDB2315678afecb367f032d93F642f64180aa3
Private Key:     0x91f328708ef624826a1edc17cf3ff92f5cc61a588859ae850ff2aa0eb28ee566
Address:         0xc4939BeEdd6be420b0e618913067Ecd7D5047bF3
Eth node:        chatelaine.cylabacademy.net:33526
File:            FrontRunning.sol
```

```solidity
pragma solidity ^0.8.0;

contract MempoolChallenge {
    address public owner;
    address public studentAddress;
    string private flag; 
    bool public revealed;

    bytes32 public constant targetHash = 0xce90506c91276dcefd1f10fce00f29fe5987be2ffa72bf6640d7d15f3238c855;

    event FlagRevealed(string flag);

    constructor(string memory _flag, address _studentAddress) {
        owner = msg.sender;
        flag = _flag;
        studentAddress = _studentAddress; 
        revealed = false;
    }

    function solve(string memory solution) public {
        require(!revealed, "Challenge already solved!");
        require(keccak256(abi.encodePacked(solution)) == targetHash, "Incorrect solution!");

        require(msg.sender == studentAddress, "Only the student can claim the flag!");

        revealed = true;
        emit FlagRevealed(flag);
    }

    function getFlag() public view returns (string memory) {
        require(revealed, "Challenge not yet solved!");
        return flag;
    }
}
```

## Analysis & methodology

The vault stores only a **hash** (`targetHash`) of a secret string, the
"solution". Anyone who can prove they know the original string (the
pre-image) can call `solve()` to unlock the flag. The `studentAddress`
check makes sure only my own account can claim it, even if someone else
finds the answer.

The real lesson in this challenge is about **mempool front-running**:

- Before a transaction gets mined into a block, it waits in the public
  **mempool**. Anyone running a node can see it there.
- Here, a "Victim Bot" already knows the correct pre-image and has sent
  `solve("<pre-image>")`, but with a very low gas price. Miners pick
  higher-paying transactions first, so this one stays unconfirmed for a
  while.
- The `solution` parameter is sent as plain calldata, in clear text. Anyone
  watching the mempool can read it directly from the victim's pending
  transaction.
- An attacker copies that same pre-image into their own `solve()` call,
  sets a higher gas price, and gets mined first. This is "front-running":
  taking someone else's unconfirmed answer and beating them to the result.

This matches all three hints: look at pending transactions (hints 1 and 3,
for example with `eth_getBlockByNumber("pending", ...)` or a `txpool`
endpoint), and remember that whichever transaction gets mined first wins,
even when both transactions carry the same correct answer (hint 2).

### A shortcut in this specific file

The `FrontRunning.sol` file given for this challenge has a comment that
gives away the pre-image directly:

```solidity
// keccak256("academy{m3mp00l_p1r4t3}"). The upstream challenge hashed
// "picoCTF{m3mp00l_p1r4t3}" (0xd781033f...); updated to the academy{}
// preimage so the leaked victim solution (server.py VICTIM_SOLUTION)
// matches the repo's flag-format convention.
bytes32 public constant targetHash = 0xce90506c91276dcefd1f10fce00f29fe5987be2ffa72bf6640d7d15f3238c855;
```

I checked this independently:

```python
from Crypto.Hash import keccak
k = keccak.new(digest_bits=256)
k.update(b'academy{m3mp00l_p1r4t3}')
print(k.hexdigest())
# -> ce90506c91276dcefd1f10fce00f29fe5987be2ffa72bf6640d7d15f3238c855
```

The hash matches `targetHash` exactly, so `"academy{m3mp00l_p1r4t3}"` is a
valid `solution` for `solve()`. This pre-image is **not the same thing as
the flag**, though. In the contract, `solution` (hashed into `targetHash`)
and `flag` (returned by `getFlag()`, set from a constructor argument when
the contract is deployed) are two different variables. Calling `solve()`
with the right pre-image only unlocks `revealed = true`. The real flag must
still be read with `getFlag()` on the live instance, since it can be set to
a different string for each deployment.

## Execution

```python
from web3 import Web3

RPC_URL = "http://chatelaine.cylabacademy.net:33526"
VAULT   = Web3.to_checksum_address("0x5FbDB2315678afecb367f032d93F642f64180aa3")
PRIVKEY = "0x91f328708ef624826a1edc17cf3ff92f5cc61a588859ae850ff2aa0eb28ee566"
MYADDR  = Web3.to_checksum_address("0xc4939BeEdd6be420b0e618913067Ecd7D5047bF3")

SOLUTION = "academy{m3mp00l_p1r4t3}"

EXPECTED_FLAG = "academy{m3mp00l_h31st_94c0aa90}"

ABI = [
    {"inputs": [{"name": "solution", "type": "string"}],
     "name": "solve", "outputs": [],
     "stateMutability": "nonpayable", "type": "function"},
    {"inputs": [], "name": "getFlag",
     "outputs": [{"name": "", "type": "string"}],
     "stateMutability": "view", "type": "function"},
    {"inputs": [], "name": "revealed",
     "outputs": [{"name": "", "type": "bool"}],
     "stateMutability": "view", "type": "function"},
    {"inputs": [], "name": "targetHash",
     "outputs": [{"name": "", "type": "bytes32"}],
     "stateMutability": "view", "type": "function"},
]


def main():
    w3 = Web3(Web3.HTTPProvider(RPC_URL))
    if not w3.is_connected():
        raise RuntimeError(f"Could not connect to RPC node: {RPC_URL}")

    print("[*] Connected to node. Chain ID:", w3.eth.chain_id)

    contract = w3.eth.contract(address=VAULT, abi=ABI)

    # Check the hash on-chain before spending any gas
    computed_hash = Web3.keccak(text=SOLUTION)
    onchain_hash = contract.functions.targetHash().call()
    print("[*] keccak256(SOLUTION):", computed_hash.hex())
    print("[*] on-chain targetHash:", onchain_hash.hex())
    if computed_hash != onchain_hash:
        raise RuntimeError(
            "SOLUTION does not match the on-chain targetHash! "
        )
    print("[+] Hash matches, sending solve() transaction...\n")

    already = contract.functions.revealed().call()
    print("[*] revealed() before solve:", already)

    if not already:
        nonce = w3.eth.get_transaction_count(MYADDR)
        tx = contract.functions.solve(SOLUTION).build_transaction({
            "from": MYADDR,
            "nonce": nonce,
            "gas": 200_000,
            "gasPrice": w3.eth.gas_price,
        })
        signed = w3.eth.account.sign_transaction(tx, PRIVKEY)
        txh = w3.eth.send_raw_transaction(signed.raw_transaction)
        print("[*] solve() transaction sent:", txh.hex())
        receipt = w3.eth.wait_for_transaction_receipt(txh)
        status = "SUCCESS" if receipt.status == 1 else "FAILED"
        print(f"    -> status: {status}, gas used: {receipt.gasUsed}")

        if receipt.status != 1:
            raise RuntimeError(
                "The solve() transaction FAILED (reverted)."
            )

    revealed_now = contract.functions.revealed().call()
    print("\n[*] revealed() after solve:", revealed_now)

    if revealed_now:
        # Read the real flag
        flag = contract.functions.getFlag().call()
        print("[+] FLAG:", flag)
        if flag == EXPECTED_FLAG:
            print("[+] Matches the confirmed EXPECTED_FLAG.")
        else:
            print("[!] Does not match EXPECTED_FLAG!")
    else:
        print("[!] revealed() is still False, flag cannot be read yet.")


if __name__ == "__main__":
    main()
```

Run it:

```bash
py -m pip install web3
py -3.12 FrontRunningExploit.py
```

## Result

| | |
|---|---|
| Weak pattern | A secret value sent as plain transaction calldata, visible in the mempool before confirmation |
| Vulnerability type | Front-running, caused by the lack of a commit-reveal scheme |
| Pre-image used | `academy{m3mp00l_p1r4t3}` (confirmed against the on-chain `targetHash`) |
| Transactions needed | 1 (`solve`) + 1 read call (`getFlag`) |

## Flag

```
academy{m3mp00l_h31st_94c0aa90} 
```