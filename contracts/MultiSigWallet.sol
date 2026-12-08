// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

/// @title Multi-Signature Wallet
/// @notice Multi-signature wallet with M-of-N confirmations
contract MultiSigWallet is ReentrancyGuard {
    struct Transaction { address to; uint256 value; bytes data; bool executed; uint256 numConfirmations; }

    address[] public owners;
    mapping(address => bool) public isOwner;
    uint256 public numConfirmationsRequired;
    uint256 public transactionCount;
    Transaction[] public transactions;
    mapping(uint256 => mapping(address => bool)) public isConfirmed;

    event Deposit(address indexed sender, uint256 amount, uint256 balance);
    event Submit(uint256 indexed txIndex, address indexed to, uint256 value, bytes data);
    event Confirm(address indexed owner, uint256 indexed txIndex);
    event Revoke(address indexed owner, uint256 indexed txIndex);
    event Execute(uint256 indexed txIndex, address indexed to, uint256 value, bytes data);

    modifier onlyOwner() { require(isOwner[msg.sender], "Not owner"); _; }
    modifier txExists(uint256 txIndex) { require(txIndex < transactionCount, "No tx"); _; }
    modifier notExecuted(uint256 txIndex) { require(!transactions[txIndex].executed, "Executed"); _; }
    modifier notConfirmed(uint256 txIndex) { require(!isConfirmed[txIndex][msg.sender], "Confirmed"); _; }

    constructor(address[] memory _owners, uint256 _numConfirmationsRequired) {
        require(_owners.length > 0, "No owners");
        require(_numConfirmationsRequired > 0 && _numConfirmationsRequired <= _owners.length, "Invalid threshold");
        for (uint256 i = 0; i < _owners.length; i++) {
            address owner = _owners[i];
            require(owner != address(0), "Zero owner");
            require(!isOwner[owner], "Duplicate owner");
            isOwner[owner] = true;
            owners.push(owner);
        }
        numConfirmationsRequired = _numConfirmationsRequired;
    }

    receive() external payable { emit Deposit(msg.sender, msg.value, address(this).balance); }

    function submit(address to, uint256 value, bytes memory data) external onlyOwner {
        transactions.push(Transaction(to, value, data, false, 0));
        transactionCount++;
        emit Submit(transactionCount - 1, to, value, data);
    }

    function confirm(uint256 txIndex) external onlyOwner txExists(txIndex) notExecuted(txIndex) notConfirmed(txIndex) {
        Transaction storage txn = transactions[txIndex];
        txn.numConfirmations++;
        isConfirmed[txIndex][msg.sender] = true;
        emit Confirm(msg.sender, txIndex);
    }

    function revoke(uint256 txIndex) external onlyOwner txExists(txIndex) notExecuted(txIndex) {
        require(isConfirmed[txIndex][msg.sender], "Not confirmed");
        Transaction storage txn = transactions[txIndex];
        txn.numConfirmations--;
        isConfirmed[txIndex][msg.sender] = false;
        emit Revoke(msg.sender, txIndex);
    }

    function execute(uint256 txIndex) external onlyOwner txExists(txIndex) notExecuted(txIndex) nonReentrant {
        Transaction storage txn = transactions[txIndex];
        require(txn.numConfirmations >= numConfirmationsRequired, "Insufficient confirmations");
        txn.executed = true;
        (bool success, ) = txn.to.call{value: txn.value}(txn.data);
        require(success, "Tx failed");
        emit Execute(txIndex, txn.to, txn.value, txn.data);
    }

    function getOwners() external view returns (address[] memory) { return owners; }
    function getTransactionCount() external view returns (uint256) { return transactionCount; }
}
