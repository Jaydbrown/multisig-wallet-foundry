// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.28;

//people can save. minimum of three wallets.
//minimum of two or three persons can approve the transaction;

contract Multisig {
  admins[] public wallet;
  address public owner;

  struct admins{
    uint256 adminId;
    bool hasSigned;
  }

  modifier canAcess(){
    uint8 signedCount = 0;
    for (uint8 i=0; i < wallet.length; i++){
      if (wallet[i].hasSigned == true ) {
        signedCount++;
      }
    }
    require(signedCount >= 2, "you are not allowed access until more than two admins have signed");
    _;
  }

  constructor(address _owner) {
    owner = _owner;
}

  mapping(address => uint256) public adminTokens;

  event succcessfullyAdded(uint256 indexed adminId, bool hasSigned);
  event successfullyRemoved(uint256 indexed adminId, uint256 timestamp);

  function deposit() public payable {
    require(msg.value > 0, "please send some ether");
  }

  function addParticipant(uint256 _adminId, bool _hasSigned) public {
    require(_adminId > 0, "please enter the adminId you wish to enter");
    for (uint8 i=0; i<wallet.length; i++){
      require(wallet[i].adminId != _adminId, "the admin has already been added");
    }
      wallet.push(admins({
        adminId: _adminId,
        hasSigned: _hasSigned
      }));
    emit succcessfullyAdded(_adminId,_hasSigned);

  }

  function removeParticipant(uint256 _adminId) public {
    require(_adminId > 0, "please enter the adminId you wish to remove");
    for (uint8 i=0; i<wallet.length; i++){
      if (_adminId == wallet[i].adminId) {
        wallet[i] = wallet[wallet.length - 1];
        wallet.pop();
        emit successfullyRemoved(_adminId, block.timestamp);
        return;
      }
  }
  }

  function signWallet() public {
    for (uint i=0; i < wallet.length; i++) {
      if (wallet[i].hasSigned == false) {
      wallet[i].hasSigned = true;
      return;
      }
    }
    require(false, "user has signed and hence can sign no further");
  }

  function accessWallet(uint256 _amount, address _to) public canAcess {
    require(_amount > 0, "please enter an amount you will like to withdraw");
    require(address(this).balance >= _amount, "insufficient contract balance");
    adminTokens[_to] += _amount;
    payable(_to).transfer(_amount);
  }

  receive() external payable {}
}


contract MultisigFactory {

    address public factoryOwner;

    struct MultisigRecord {
        address multisigAddress;
        address owner;
        uint256 createdAt;
    }

    MultisigRecord[] public allWallets;
    mapping(address => MultisigRecord[]) public ownerWallets;

    event WalletCreated(address indexed multisigAddress, address indexed owner, uint256 timestamp);

    constructor() {
        factoryOwner = msg.sender;
    }

    function createWallet() public returns (address) {
        Multisig newWallet = new Multisig(msg.sender);

        MultisigRecord memory record = MultisigRecord({
            multisigAddress: address(newWallet),
            owner: msg.sender,
            createdAt: block.timestamp
        });

        allWallets.push(record);
        ownerWallets[msg.sender].push(record);

        emit WalletCreated(address(newWallet), msg.sender, block.timestamp);
        return address(newWallet);
    }

    function getMyWallets() public view returns (MultisigRecord[] memory) {
        return ownerWallets[msg.sender];
    }

    function getAllWallets() public view returns (MultisigRecord[] memory) {
        return allWallets;
    }

    function getTotalWallets() public view returns (uint256) {
        return allWallets.length;
    }
}