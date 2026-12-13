pragma solidity ^0.8.0;

contract MempoolChallenge {
    address public owner;
    address public studentAddress;
    string private flag; 
    bool public revealed;
    
    // keccak256("academy{m3mp00l_p1r4t3}"). The upstream challenge hashed
    // "picoCTF{m3mp00l_p1r4t3}" (0xd781033f...); updated to the academy{} preimage
    // so the leaked victim solution (server.py VICTIM_SOLUTION) matches the repo's
    // flag-format convention. The contract is recompiled at build (hardhat compile).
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